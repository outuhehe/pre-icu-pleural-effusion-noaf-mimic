#!/usr/bin/env python3
# run_noaf_all.py
# Cross-platform master pipeline for the NOAF CT pleural effusion study.
# Reads local Parquet/CSV files through in-process DuckDB, runs the MIMIC-IV
# and eICU-CRD SQL chain, CT report parsing, R analysis scripts, R figure
# scripts, and expected-output verification. No database server is required.
# ASCII only.

from __future__ import annotations

import argparse
import configparser
import glob
import hashlib
import json
import locale
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

try:
    import duckdb
except Exception:
    duckdb = None


MIMIC_REQUIRED_TABLES = [
    ("mimiciv_hosp", "patients"),
    ("mimiciv_hosp", "admissions"),
    ("mimiciv_hosp", "diagnoses_icd"),
    ("mimiciv_icu", "icustays"),
    ("mimiciv_icu", "chartevents"),
    ("mimiciv_note", "radiology"),
    ("mimiciv_note", "radiology_detail"),
    ("mimiciv_derived", "age"),
    ("mimiciv_derived", "apsiii"),
    ("mimiciv_derived", "charlson"),
    ("mimiciv_derived", "chemistry"),
    ("mimiciv_derived", "creatinine_baseline"),
    ("mimiciv_derived", "first_day_bg"),
    ("mimiciv_derived", "first_day_lab"),
    ("mimiciv_derived", "first_day_sofa"),
    ("mimiciv_derived", "kdigo_stages"),
    ("mimiciv_derived", "rrt"),
    ("mimiciv_derived", "sapsii"),
    ("mimiciv_derived", "vasoactive_agent"),
    ("mimiciv_derived", "ventilation"),
]

EICU_REQUIRED_TABLES = [
    ("eicu_crd", "patient"),
    ("eicu_crd", "diagnosis"),
    ("eicu_crd", "lab"),
    ("eicu_crd", "treatment"),
    ("eicu_crd", "pasthistory"),
    ("eicu_crd", "apachepatientresult"),
    ("eicu_crd", "apachepredvar"),
]

PACKAGE_REQUIRED_FILES = [
    "code/sql/cxr_probe_01_build.sql",
    "code/sql/217_noaf_flow_counts.sql",
    "code/sql/218_eicu_noaf_assert.sql",
    "code/sql/219_noaf_negative_control.sql",
    "code/R/194_ct_noaf_models.R",
    "code/R/209_noaf_negative_control.R",
    "code/R/210_eicu_hospital_sens.R",
    "code/figures/make_noaf_flow.R",
    "code/tools/helpers/142_parse_ct_reports_v2.py",
    "code/tools/helpers/verify_expected_outputs.py",
    "docs/cxr_142_manual_overrides.csv",
    "docs/DATA_SETUP.md",
    "code/tests/test_package.py",
    "code/tests/pipeline_selftest.py",
    "code/tests/sql_bind_check.py",
    "code/tests/r_selftest.R",
    "environment/requirements-analysis.txt",
    "environment/README.md",
]

SCHEMA_ALIASES = {
    "mimiciv_hosp": ["mimiciv_hosp", "hosp"],
    "mimiciv_icu": ["mimiciv_icu", "icu"],
    "mimiciv_note": ["mimiciv_note", "note"],
    "mimiciv_derived": ["mimiciv_derived", "derived"],
    "eicu_crd": ["eicu_crd", "eicu", "eicu-crd"],
}

TABLE_ALIASES = {
    ("mimiciv_note", "radiology_detail"): ["radiology_detail", "radiology-detail"],
}


def decode_bytes(data: bytes) -> str:
    encs = ["utf-8", locale.getpreferredencoding(False) or "utf-8", "latin-1"]
    seen = set()
    for enc in encs:
        if not enc or enc in seen:
            continue
        seen.add(enc)
        try:
            return data.decode(enc)
        except UnicodeDecodeError:
            continue
    return data.decode("utf-8", errors="replace")


def read_config(path: Path) -> configparser.ConfigParser:
    cp = configparser.ConfigParser()
    if path.is_file():
        cp.read(str(path), encoding="utf-8")
    return cp


def cfg_get(cp: configparser.ConfigParser, section: str, key: str, default: str = "") -> str:
    try:
        value = cp.get(section, key)
    except Exception:
        return default
    return value.strip() if isinstance(value, str) else default


def pick(cli_value, env_name: str, cfg_value: str, default: str) -> str:
    if cli_value is not None and str(cli_value).strip() != "":
        return str(cli_value).strip()
    env_value = os.environ.get(env_name)
    if env_value is not None and env_value.strip() != "":
        return env_value.strip()
    if cfg_value is not None and str(cfg_value).strip() != "":
        return str(cfg_value).strip()
    return default


def glob_paths(patterns):
    found = []
    for pattern in patterns:
        if not pattern:
            continue
        for item in sorted(glob.glob(pattern), reverse=True):
            if item and os.path.isfile(item):
                found.append(item)
    return found


def resolve_executable(explicit: str, command_names, candidates) -> str:
    if explicit:
        exp = os.path.expanduser(explicit)
        if os.path.isfile(exp):
            return os.path.abspath(exp)
        found = shutil.which(explicit)
        if found:
            return found
        raise RuntimeError("Executable not found: " + explicit)
    for candidate in candidates:
        if candidate and os.path.isfile(candidate):
            return candidate
    for name in command_names:
        found = shutil.which(name)
        if found:
            return found
    return ""


def find_rscript(explicit: str) -> str:
    patterns = []
    if os.name == "nt":
        pf = os.environ.get("ProgramFiles", r"C:\Program Files")
        local = os.environ.get("LOCALAPPDATA", "")
        patterns += [
            os.path.join(pf, "R", "R-*", "bin", "Rscript.exe"),
            os.path.join(local, "R", "R-*", "bin", "Rscript.exe"),
            os.path.join(local, "Programs", "R", "R-*", "bin", "Rscript.exe"),
            r"D:\R\R-*\bin\Rscript.exe",
            r"D:\R-*\bin\Rscript.exe",
            r"C:\R-*\bin\Rscript.exe",
        ]
        explicit_candidates = [
            os.path.join(pf, "R", "R-4.6.1", "bin", "Rscript.exe"),
            os.path.join(pf, "R", "R-4.5.1", "bin", "Rscript.exe"),
        ]
    else:
        patterns += [
            "/Library/Frameworks/R.framework/Resources/bin/Rscript",
            "/usr/lib/R/bin/Rscript",
            "/opt/homebrew/opt/r/bin/Rscript",
        ]
        explicit_candidates = [
            "/usr/bin/Rscript",
            "/usr/local/bin/Rscript",
            "/opt/homebrew/bin/Rscript",
        ]
    candidates = glob_paths(patterns) + explicit_candidates
    return resolve_executable(explicit, ["Rscript", "rscript"], candidates)


def split_sql(text: str):
    """Split a DuckDB SQL script on semicolons outside single-quoted strings."""
    stmts = []
    buf = []
    i = 0
    n = len(text)
    in_s = False
    while i < n:
        c = text[i]
        if c == "'":
            if in_s and i + 1 < n and text[i + 1] == "'":
                buf.append("''")
                i += 2
                continue
            in_s = not in_s
            buf.append(c)
            i += 1
            continue
        if not in_s and c == "-" and i + 1 < n and text[i + 1] == "-":
            j = text.find("\n", i)
            if j < 0:
                break
            i = j + 1
            continue
        if not in_s and c == ";":
            s = "".join(buf).strip()
            if s:
                stmts.append(s)
            buf = []
            i += 1
            continue
        buf.append(c)
        i += 1
    s = "".join(buf).strip()
    if s:
        stmts.append(s)
    return stmts


class Runner:
    def __init__(self, args, root: Path, config: configparser.ConfigParser):
        self.args = args
        self.root = root
        self.config = config
        self.sql_dir = root / "code" / "sql"
        self.r_dir = root / "code" / "R"
        self.fig_dir = root / "code" / "figures"
        self.helper_dir = root / "code" / "tools" / "helpers"
        self.out_dir = root / "out"
        self.results_dir = root / "results"
        self.log_dir = root / "logs"
        self.stage = getattr(args, "stage", "all")
        self.stage_timings = []
        self.run_t0 = time.time()
        self.dry_run = bool(args.dry_run)
        data_default = str(root / "data")
        self.data_dir = Path(pick(args.data_dir, "NOAF_DATA_DIR",
                                  cfg_get(config, "data", "dir"), data_default)).resolve()
        self.rscript = find_rscript(pick(args.rscript, "RSCRIPT",
                                        cfg_get(config, "executables", "rscript"), ""))
        self.env = os.environ.copy()
        self.env["MIMIC_PROJ"] = str(root)
        self.con = None
        self.duckdb_version = ""

    def log_path(self, tag: str) -> Path:
        return self.log_dir / (tag + ".log")

    def append_run_log(self, line: str) -> None:
        path = self.log_dir / "run.log"
        with open(path, "a", encoding="ascii") as fh:
            fh.write(line + "\n")

    def log_timing(self, tag: str, seconds: float) -> None:
        self.stage_timings.append({"tag": tag, "seconds": round(seconds, 3)})
        path = self.log_dir / "timings.csv"
        write_header = not path.is_file()
        with open(path, "a", encoding="ascii", newline="") as fh:
            if write_header:
                fh.write("tag,seconds\n")
            fh.write("{},{:.3f}\n".format(tag, seconds))

    def run_stream(self, cmd, tag: str) -> None:
        log = self.log_path(tag)
        t0 = time.time()
        with open(log, "wb") as fh:
            try:
                proc = subprocess.Popen(
                    cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    env=self.env, cwd=str(self.root),
                )
            except FileNotFoundError as exc:
                raise RuntimeError("Command not found for {}: {}".format(tag, exc))
            if proc.stdout is None:
                raise RuntimeError("No stdout pipe for " + tag)
            for raw in iter(proc.stdout.readline, b""):
                fh.write(raw)
                sys.stdout.write(decode_bytes(raw))
                sys.stdout.flush()
            rc = proc.wait()
        elapsed = time.time() - t0
        if rc != 0:
            if self.log_dir.is_dir():
                self.append_run_log("FAILED {} {:.1f}s rc={}".format(tag, elapsed, rc))
            raise RuntimeError("Command failed ({}): {}; see {}".format(rc, tag, log))
        self.log_timing(tag, elapsed)
        self.append_run_log("DONE {} {:.1f}s".format(tag, elapsed))
        print("  done {} in {:.1f}s".format(tag, elapsed))

    def table_source(self, schema: str, table: str):
        """Return (kind, path) for a table file in the reviewer data folder."""
        dirs = SCHEMA_ALIASES.get(schema, [schema])
        names = TABLE_ALIASES.get((schema, table), [table])
        exts = [".parquet", ".csv.gz", ".csv"]
        for d in dirs:
            base = self.data_dir / d
            for name in names:
                for ext in exts:
                    p = base / (name + ext)
                    if p.is_file():
                        kind = "parquet" if ext == ".parquet" else "csv"
                        return kind, str(p).replace("\\", "/")
                sub = base / name
                if sub.is_dir():
                    parts = sorted(sub.glob("*.parquet"))
                    if parts:
                        return "parquet", str(sub / "*.parquet").replace("\\", "/")
        for d in dirs:
            for name in names:
                for ext in exts:
                    p = self.data_dir / (d + "." + name + ext)
                    if p.is_file():
                        kind = "parquet" if ext == ".parquet" else "csv"
                        return kind, str(p).replace("\\", "/")
        return None

    def make_view(self, schema: str, table: str, source) -> None:
        kind, path = source
        esc = path.replace("'", "''")
        if kind == "parquet":
            src = "read_parquet('{}', union_by_name=true)".format(esc)
        else:
            src = "read_csv_auto('{}', header=true, union_by_name=true)".format(esc)
        self.con.execute("CREATE SCHEMA IF NOT EXISTS " + schema)
        self.con.execute("CREATE VIEW {}.{} AS SELECT * FROM {}".format(schema, table, src))

    def required_tables(self, for_preflight: bool = False):
        if self.stage == "mimic":
            return MIMIC_REQUIRED_TABLES
        if self.stage == "eicu":
            return EICU_REQUIRED_TABLES
        if self.stage in ("all",) or for_preflight:
            return MIMIC_REQUIRED_TABLES + EICU_REQUIRED_TABLES
        return []

    def data_files(self, required):
        found = []
        missing = []
        for schema, table in required:
            src = self.table_source(schema, table)
            if src is None:
                missing.append("{}.{}".format(schema, table))
            else:
                found.append((schema, table, src))
        return found, missing

    def prepare_duckdb(self, required) -> None:
        if duckdb is None:
            raise RuntimeError(
                "Python package 'duckdb' is not installed. Install it with: "
                "python -m pip install duckdb==1.4.3"
            )
        if self.con is not None:
            return
        self.duckdb_version = getattr(duckdb, "__version__", "unknown")
        self.con = duckdb.connect(":memory:")
        self.con.execute("SET preserve_insertion_order=false")
        try:
            cpu = os.cpu_count() or 2
            self.con.execute("SET threads=" + str(max(1, min(cpu, 8))))
        except Exception:
            pass
        found, missing = self.data_files(required)
        if missing:
            raise RuntimeError(self.missing_data_message(missing))
        for schema, table, src in found:
            self.make_view(schema, table, src)
        # Optional derived-concept fingerprint when icustay_detail is provided.
        src = self.table_source("mimiciv_derived", "icustay_detail")
        if src is not None:
            self.make_view("mimiciv_derived", "icustay_detail", src)
            row = self.con.execute(
                "SELECT data_type FROM information_schema.columns "
                "WHERE table_schema='mimiciv_derived' AND table_name='icustay_detail' "
                "AND column_name='admission_age'"
            ).fetchone()
            if row:
                dtype = str(row[0])
                print("PREFLIGHT  icustay_detail.admission_age type: {}".format(dtype))
                if dtype.lower() in ("bigint", "integer"):
                    raise RuntimeError(
                        "Derived concept fingerprint mismatch: mimiciv_derived.icustay_detail.admission_age "
                        "has type {} (post-332f0aa1). Rebuild mimiciv_derived with MIT-LCP/mimic-code "
                        "commit a817804b714960e485d29e5507f06c7fddd76459; see docs/DERIVED_CONCEPTS.md.".format(dtype)
                    )
        else:
            print("PREFLIGHT  derived concept fingerprint: SKIP (icustay_detail.admission_age not found)")

    def missing_data_message(self, missing) -> str:
        lines = [
            "Missing required input tables under {}: {}".format(self.data_dir, ", ".join(missing)),
            "Expected layout:",
            "  <data-dir>/mimiciv_hosp/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/mimiciv_icu/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/mimiciv_note/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/mimiciv_note/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/mimiciv_derived/<table>.parquet|.csv.gz|.csv",
            "  <data-dir>/eicu_crd/<table>.parquet|.csv.gz|.csv",
            "Aliases hosp, icu, note, cxr, derived and eicu are also accepted. See docs/DATA_SETUP.md.",
        ]
        return "\n".join(lines)

    def write_sql_log(self, tag: str, lines) -> None:
        path = self.log_path(tag)
        with open(path, "w", encoding="ascii", newline="\n") as fh:
            for line in lines:
                fh.write(line + "\n")

    def execute_sql_file(self, filename: str, tag: str) -> None:
        path = self.sql_dir / filename
        print("SQL  " + tag)
        if self.dry_run:
            print("  duckdb -f {}".format(path))
            return
        if not path.is_file():
            raise RuntimeError("Missing SQL file: " + str(path))
        text = path.read_text(encoding="ascii")
        stmts = split_sql(text)
        t0 = time.time()
        lines = ["FILE " + filename, "STATEMENTS " + str(len(stmts))]
        for idx, stmt in enumerate(stmts, 1):
            try:
                res = self.con.execute(stmt)
                if res.description is not None:
                    rows = res.fetchall()
                    lines.append("QUERY {} rows={}".format(idx, len(rows)))
                    for row in rows[:20]:
                        lines.append("  " + " | ".join("" if v is None else str(v) for v in row))
            except Exception as exc:
                lines.append("ERROR statement {}: {}".format(idx, exc))
                self.write_sql_log(tag, lines)
                raise RuntimeError("DuckDB SQL failed in {} statement {}: {}".format(
                    filename, idx, exc))
        self.write_sql_log(tag, lines)
        elapsed = time.time() - t0
        self.log_timing(tag, elapsed)
        self.append_run_log("DONE {} {:.1f}s".format(tag, elapsed))
        print("  done {} in {:.1f}s".format(tag, elapsed))

    def export_table_csv(self, table: str, filename: str, tag: str) -> None:
        dest = self.out_dir / filename
        dest_fwd = str(dest).replace("\\", "/")
        print("SQL  " + tag)
        if self.dry_run:
            print("  duckdb export {} -> {}".format(table, dest_fwd))
            return
        if not re.match(r"^[A-Za-z0-9_]+\.[A-Za-z0-9_]+$", table):
            raise RuntimeError("Unexpected table name: " + table)
        dest_escaped = dest_fwd.replace("'", "''")
        sql = (
            "COPY (SELECT * FROM {} ORDER BY ALL) TO '{}' "
            "(FORMAT CSV, HEADER true)"
        ).format(table, dest_escaped)
        t0 = time.time()
        n = self.con.execute("SELECT count(*) FROM " + table).fetchone()[0]
        self.con.execute(sql)
        self.write_sql_log(tag, ["EXPORT " + table + " rows=" + str(n) + " -> " + filename])
        elapsed = time.time() - t0
        self.log_timing(tag, elapsed)
        self.append_run_log("DONE {} {:.1f}s".format(tag, elapsed))
        print("  done {} in {:.1f}s ({} rows)".format(tag, elapsed, n))

    def export_query_csv(self, sql: str, filename: str, tag: str) -> None:
        dest = self.out_dir / filename
        esc = str(dest).replace("\\", "/").replace("'", "''")
        print("SQL  " + tag)
        if self.dry_run:
            print("  duckdb export query -> {}".format(dest))
            return
        t0 = time.time()
        self.con.execute("COPY ({}) TO '{}' (FORMAT CSV, HEADER true)".format(sql, esc))
        elapsed = time.time() - t0
        self.write_sql_log(tag, ["EXPORT QUERY -> " + filename])
        self.log_timing(tag, elapsed)
        self.append_run_log("DONE {} {:.1f}s".format(tag, elapsed))
        print("  done {} in {:.1f}s".format(tag, elapsed))

    def insert_flags_from_csv(self, csv_path: Path, tag: str) -> None:
        print("SQL  " + tag)
        if self.dry_run:
            print("  duckdb load ct_report_flags <- {}".format(csv_path))
            return
        esc = str(csv_path).replace("\\", "/").replace("'", "''")
        t0 = time.time()
        self.con.execute("DELETE FROM work_cxr.ct_report_flags")
        self.con.execute(
            "INSERT INTO work_cxr.ct_report_flags "
            "SELECT * FROM read_csv_auto('{}', header=true, nullstr='')".format(esc)
        )
        n = self.con.execute("SELECT count(*) FROM work_cxr.ct_report_flags").fetchone()[0]
        elapsed = time.time() - t0
        self.write_sql_log(tag, ["LOAD ct_report_flags rows=" + str(n)])
        self.log_timing(tag, elapsed)
        self.append_run_log("DONE {} {:.1f}s".format(tag, elapsed))
        print("  done {} in {:.1f}s ({} rows)".format(tag, elapsed, n))

    def scalar(self, sql: str):
        row = self.con.execute(sql).fetchone()
        return row[0] if row else None

    def verify_flutter_assert(self, tag: str) -> None:
        print("ASSERT " + tag)
        if self.dry_run:
            return
        n = int(self.scalar(
            "SELECT count(*) FROM work_cxr.ct_noaf_gate "
            "WHERE prior_af = 0 AND af_flutter_icu = 1"
        ))
        if n <= 0:
            raise RuntimeError("flutter hit count is zero after trim fix")
        self.write_sql_log(tag, ["flutter_hits=" + str(n)])
        print("  flutter hits in no-prior-AF gate: {}".format(n))

    def verify_mimic_flow_assert(self, tag: str) -> None:
        print("ASSERT " + tag)
        if self.dry_run:
            return
        rows = self.con.execute(
            "SELECT key, CAST(value AS BIGINT) FROM work_cxr.noaf_flow_counts"
        ).fetchall()
        vals = {str(k): int(v) for k, v in rows}
        expected = {
            "ct_cohort_outcomes_n": 5187,
            "excluded_esrd_rrt_n": 114,
            "gate_n": 5073,
            "excluded_prior_af_n": 282,
            "no_prior_af_n": 4791,
            "excluded_missing_cov_n": 4,
            "analytic_n": 4787,
            "exposed_n": 1254,
            "exposed_events": 310,
            "total_noaf_events": 686,
        }
        for key, want in expected.items():
            got = vals.get(key)
            if got != want:
                raise RuntimeError("{} expected {} got {}".format(key, want, got))
        relations = [
            ("analytic_n", vals["analytic_n"],
             vals["no_prior_af_n"] - vals["excluded_missing_cov_n"]),
            ("gate_n", vals["gate_n"],
             vals["excluded_prior_af_n"] + vals["no_prior_af_n"]),
            ("exposure arms", vals["exposed_n"] + vals["unexposed_n"],
             vals["no_prior_af_n"]),
            ("event arms", vals["exposed_events"] + vals["unexposed_events"],
             vals["total_noaf_events"]),
        ]
        for name, lhs, rhs in relations:
            if lhs != rhs:
                raise RuntimeError("Flow count relation failed: {} ({} != {})".format(
                    name, lhs, rhs))
        self.write_sql_log(tag, ["flow count assertions passed"])
        print("  MIMIC flow count assertions passed")

    def verify_eicu_assert_table(self, tag: str) -> None:
        print("ASSERT " + tag)
        if self.dry_run:
            return
        rows = self.con.execute(
            "SELECT check_name, observed, expected FROM work_cxr_eicu.noaf_assert "
            "WHERE NOT passed"
        ).fetchall()
        if rows:
            msg = "; ".join("{} observed={} expected={}".format(*r) for r in rows)
            raise RuntimeError("eICU NOAF SQL assertions failed: " + msg)
        n = int(self.scalar("SELECT count(*) FROM work_cxr_eicu.noaf_assert"))
        self.write_sql_log(tag, ["eICU assertions passed=" + str(n)])
        print("  eICU NOAF SQL assertions passed ({})".format(n))

    def invoke_python_script(self, path: Path, tag: str) -> None:
        print("PY   " + tag)
        if self.dry_run:
            print("  python {}".format(path))
            return
        if not path.is_file():
            raise RuntimeError("Missing Python script: " + str(path))
        cmd = [sys.executable, str(path)]
        self.run_stream(cmd, tag)

    def invoke_r_script(self, path: Path, tag: str) -> None:
        print("R    " + tag)
        if self.dry_run:
            print("  Rscript {}".format(path))
            return
        if not path.is_file():
            raise RuntimeError("Missing R script: " + str(path))
        cmd = [self.rscript, str(path)]
        self.run_stream(cmd, tag)

    def invoke_figure(self, path: Path, tag: str) -> None:
        print("FIG  " + tag)
        if self.dry_run:
            print("  Rscript {}".format(path))
            return
        if not path.is_file():
            raise RuntimeError("Missing figure script: " + str(path))
        cmd = [self.rscript, str(path)]
        self.run_stream(cmd, tag)

    def check_package_files(self) -> None:
        missing_files = [rel for rel in PACKAGE_REQUIRED_FILES if not (self.root / rel).is_file()]
        if missing_files:
            raise RuntimeError("Missing required package files: " + ", ".join(missing_files))
        expected_dir = self.root / "expected_output"
        expected_csv = sorted(expected_dir.glob("*.csv")) if expected_dir.is_dir() else []
        print("PREFLIGHT  expected_output CSV files: {}".format(len(expected_csv)))
        if not expected_csv:
            raise RuntimeError("Missing expected_output/*.csv; extract the complete package before running.")

    def run_preflight(self) -> None:
        print("PREFLIGHT  checking package files and local data files")
        self.check_package_files()
        if duckdb is None:
            raise RuntimeError(
                "Python package 'duckdb' is not installed. Install it with: "
                "python -m pip install duckdb==1.4.3"
            )
        required = self.required_tables(for_preflight=True)
        if self.stage == "mimic":
            labels = [("MIMIC-IV", MIMIC_REQUIRED_TABLES)]
        elif self.stage == "eicu":
            labels = [("eICU-CRD", EICU_REQUIRED_TABLES)]
        else:
            labels = [("MIMIC-IV", MIMIC_REQUIRED_TABLES), ("eICU-CRD", EICU_REQUIRED_TABLES)]
        for label, tables in labels:
            found, missing = self.data_files(tables)
            print("PREFLIGHT  checking {} required tables ({})".format(label, len(tables)))
            if missing:
                raise RuntimeError(self.missing_data_message(missing))
            print("PREFLIGHT  {} required tables: OK".format(label))
        self.prepare_duckdb(required)
        # Verify each view binds by selecting zero rows.
        for schema, table in required:
            try:
                self.con.execute("SELECT * FROM {}.{} LIMIT 0".format(schema, table)).fetchall()
            except Exception as exc:
                raise RuntimeError("Cannot read {}.{}: {}".format(schema, table, exc))
        print("PREFLIGHT  data directory: {}".format(self.data_dir))
        print("PREFLIGHT  DuckDB version: {}".format(self.duckdb_version))
        print("PREFLIGHT RESULT: PASS")

    def check_overwrite_gate(self) -> None:
        if self.dry_run or self.args.preflight or self.args.overwrite:
            return
        if self.stage not in ("all", "verify"):
            return
        if (self.results_dir / "run_summary.json").is_file():
            raise RuntimeError(
                "Existing verified results found in results/. Pass --overwrite to replace them "
                "or choose a different --project-root."
            )
        marker = self.log_dir / "run_summary.json"
        if marker.is_file():
            try:
                status = json.loads(marker.read_text(encoding="ascii")).get("status")
            except Exception:
                status = ""
            if status == "PASS":
                raise RuntimeError(
                    "Existing verified run found in logs/run_summary.json. Pass --overwrite "
                    "to replace results, or choose a different --project-root."
                )

    def local_preflight(self) -> None:
        print("PREFLIGHT  checking package files and expected outputs only")
        self.check_package_files()
        print("PREFLIGHT RESULT: PASS")

    def collect_results(self) -> None:
        expected_dir = self.root / "expected_output"
        expected_csv = sorted(expected_dir.glob("*.csv")) if expected_dir.is_dir() else []
        self.results_dir.mkdir(parents=True, exist_ok=True)
        for src in expected_csv:
            dst = self.results_dir / src.name
            if not (self.out_dir / src.name).is_file():
                raise RuntimeError("Missing output for results directory: " + src.name)
            shutil.copy2(str(self.out_dir / src.name), str(dst))
        print("RESULTS  copied {} verified CSVs to {}".format(len(expected_csv), self.results_dir))

    def write_run_summary(self, verified: bool) -> None:
        items = []
        if self.results_dir.is_dir():
            for path in sorted(self.results_dir.glob("*.csv")):
                data = path.read_bytes()
                items.append({
                    "file": path.name,
                    "bytes": len(data),
                    "sha256": hashlib.sha256(data).hexdigest(),
                })
        summary = {
            "status": "PASS" if verified else "COMPLETED",
            "stage": self.stage,
            "seconds": round(time.time() - self.run_t0, 3),
            "root": str(self.root),
            "out_dir": "out",
            "results_dir": "results" if self.results_dir.is_dir() else "",
            "engine": "duckdb",
            "duckdb_version": self.duckdb_version,
            "data_dir": str(self.data_dir),
            "rscript": self.rscript,
            "python": sys.executable,
            "python_version": sys.version.split()[0],
            "platform": sys.platform,
            "timings": self.stage_timings,
            "results": items,
        }
        path = self.log_dir / "run_summary.json"
        text = json.dumps(summary, indent=2, sort_keys=True) + "\n"
        with open(path, "w", encoding="ascii") as fh:
            fh.write(text)
        if self.results_dir.is_dir():
            with open(self.results_dir / "run_summary.json", "w", encoding="ascii") as fh:
                fh.write(text)
        print("SUMMARY  wrote {}".format(path))

    def run(self) -> int:
        stage = self.stage
        need_db = stage in ("all", "mimic", "eicu")
        need_r = stage in ("all", "r", "figures")
        self.check_overwrite_gate()
        print("Project root: {}".format(self.root))
        print("Stage: {}".format(stage))
        print("Engine: DuckDB (in-process; no database server)")
        print("Data dir: {}".format(self.data_dir))
        print("Rscript: {}".format(self.rscript or "<not found>"))
        print("Python: {}".format(sys.executable))
        if not self.dry_run:
            self.out_dir.mkdir(parents=True, exist_ok=True)
            self.log_dir.mkdir(parents=True, exist_ok=True)
            for stale in ("timings.csv", "run.log"):
                stale_path = self.log_dir / stale
                if stale_path.exists():
                    stale_path.unlink()
            self.run_t0 = time.time()
            self.append_run_log("START {}".format(time.strftime("%Y-%m-%d %H:%M:%S")))
            self.append_run_log("STAGE {}".format(stage))
            self.append_run_log("ROOT {}".format(self.root))
            self.append_run_log("ENGINE DUCKDB")
            self.append_run_log("DATADIR {}".format(self.data_dir))
            self.append_run_log("RSCRIPT {}".format(self.rscript))
            self.append_run_log("PYTHON {}".format(sys.executable))
        if self.args.preflight:
            self.run_preflight()
            return 0
        if (need_db or need_r) and not self.rscript:
            raise RuntimeError("Rscript not found. Install R or pass --rscript / set RSCRIPT.")
        if not self.dry_run and not self.args.skip_preflight:
            if need_db:
                self.run_preflight()
            else:
                self.local_preflight()
        if stage in ("all", "mimic"):
            self.run_mimic_stage()
        if stage in ("all", "eicu"):
            self.run_eicu_stage()
        if self.con is not None:
            self.con.close()
            self.con = None
        if stage in ("all", "r"):
            self.run_r_stage()
        if stage in ("all", "figures"):
            self.run_figures_stage()
        verified = False
        if stage in ("all", "verify") and not self.args.skip_verify:
            vpath = self.helper_dir / "verify_expected_outputs.py"
            if vpath.is_file():
                self.invoke_python_script(vpath, "py_verify_expected")
                verified = not self.dry_run
            else:
                raise RuntimeError("Missing verifier: " + str(vpath))
        if not self.dry_run:
            if verified:
                self.collect_results()
            self.write_run_summary(verified)
            self.append_run_log("FINISHED {:.1f}s".format(time.time() - self.run_t0))
        print("DONE. Stage {} complete; private outputs are in {}".format(stage, self.out_dir))
        return 0

    def run_mimic_stage(self) -> None:
        if not self.dry_run and self.con is None:
            self.prepare_duckdb(MIMIC_REQUIRED_TABLES)
        self.execute_sql_file("cxr_probe_01_build.sql", "sql_mimic_01_probe")
        self.execute_sql_file("cxr_main_01_build.sql", "sql_mimic_02_main")
        self.execute_sql_file("142_build_pre24.sql", "sql_mimic_142_pre24")
        override_src = self.root / "docs" / "cxr_142_manual_overrides.csv"
        override_dst = self.out_dir / "cxr_142_manual_overrides.csv"
        print("COPY docs/cxr_142_manual_overrides.csv")
        if not self.dry_run:
            if override_src.is_file():
                shutil.copy2(str(override_src), str(override_dst))
        self.export_query_csv(
            "SELECT note_id, stay_id, body FROM work_cxr.ct_all_pre24 "
            "ORDER BY stay_id, note_id",
            "cxr_142_reports_body.csv", "export_mimic_142_reports",
        )
        self.invoke_python_script(
            self.helper_dir / "142_parse_ct_reports_v2.py",
            "py_142_parse_ct_reports_v2",
        )
        self.execute_sql_file("142a_create_report_flags.sql", "sql_mimic_142a_flags")
        self.insert_flags_from_csv(self.out_dir / "cxr_142_report_flags_v2.csv",
                                   "load_mimic_142_flags")
        self.execute_sql_file("142_ct_all_exposure.sql", "sql_mimic_142_exposure")
        self.execute_sql_file("143_ct_cohort_base.sql", "sql_mimic_143_base")
        self.execute_sql_file("144_ct_cohort_outcomes.sql", "sql_mimic_144_outcomes")
        self.execute_sql_file("152_ct_pre_icu_aki.sql", "sql_mimic_152_preaki")
        self.execute_sql_file("192_ct_noaf_gate.sql", "sql_mimic_192_gate")
        self.verify_flutter_assert("assert_mimic_flutter")
        self.execute_sql_file("206_noaf_cov_extra.sql", "sql_mimic_206_cov")
        self.execute_sql_file("215_noaf_cov_prior.sql", "sql_mimic_215_cov_prior")
        self.execute_sql_file("217_noaf_flow_counts.sql", "sql_mimic_217_flow")
        self.verify_mimic_flow_assert("assert_mimic_flow_counts")
        self.execute_sql_file("219_noaf_negative_control.sql", "sql_mimic_219_neg_control")
        exports = [
            ("work_cxr.ct_noaf_gate", "cxr_192_ct_noaf_gate.csv", "export_mimic_192"),
            ("work_cxr.ct_noaf_gate_incl_esrd", "cxr_192_ct_noaf_gate_incl_esrd.csv", "export_mimic_192_incl_esrd"),
            ("work_cxr.ct_noaf_cov_extra", "cxr_206_noaf_cov_extra.csv", "export_mimic_206"),
            ("work_cxr.ct_noaf_cov_prior", "cxr_215_noaf_cov_prior.csv", "export_mimic_215"),
            ("work_cxr.noaf_flow_counts", "cxr_217_noaf_flow_counts.csv", "export_mimic_217"),
            ("work_cxr.ct_noaf_negative_control", "cxr_219_noaf_negative_control.csv", "export_mimic_219"),
            ("work_cxr.ct_sens_preaki", "cxr_152_ct_sens_preaki.csv", "export_mimic_152_preaki"),
        ]
        for table, fname, tag in exports:
            self.export_table_csv(table, fname, tag)

    def run_eicu_stage(self) -> None:
        if not self.dry_run and self.con is None:
            self.prepare_duckdb(EICU_REQUIRED_TABLES)
        self.execute_sql_file("140_eicu_pleural_effusion_make30.sql", "sql_eicu_140_base")
        self.execute_sql_file("196_eicu_noaf_gate.sql", "sql_eicu_196_gate")
        self.execute_sql_file("207_eicu_noaf_cov_extra.sql", "sql_eicu_207_cov")
        self.execute_sql_file("218_eicu_noaf_assert.sql", "sql_eicu_218_assert")
        self.verify_eicu_assert_table("assert_eicu_flow_counts")
        self.export_table_csv("work_cxr_eicu.noaf_gate", "cxr_196_eicu_noaf_gate.csv",
                              "export_eicu_196")
        self.export_table_csv("work_cxr_eicu.noaf_cov_extra", "cxr_207_eicu_noaf_cov_extra.csv",
                              "export_eicu_207")

    def run_r_stage(self) -> None:
        r_order = [
            ("193_noaf_table1.R", "r_193_table1"),
            ("194_ct_noaf_models.R", "r_194_models"),
            ("197_eicu_noaf_models.R", "r_197_eicu_models"),
            ("198_eicu_noaf_table1.R", "r_198_eicu_table1"),
            ("199_noaf_ct_size.R", "r_199_size"),
            ("200_noaf_excl_chf.R", "r_200_excl"),
            ("201_noaf_after24.R", "r_201_after24"),
            ("202_noaf_early24.R", "r_202_early24"),
            ("203_noaf_missing_tables.R", "r_203_missing"),
            ("204_noaf_fig3_cif.R", "r_204_cif"),
            ("205_noaf_subgroups.R", "r_205_subgroups"),
            ("206_noaf_cov_models.R", "r_206_models"),
            ("208_noaf_age_valve_sens.R", "r_208_sens"),
            ("209_noaf_negative_control.R", "r_209_neg_control"),
            ("210_eicu_hospital_sens.R", "r_210_eicu_hosp"),
            ("214_noaf_baseline_pvalues.R", "r_214_p"),
            ("216_noaf_timing.R", "r_216_timing"),
            ("999_session_info.R", "r_999_session_info"),
        ]
        for fname, tag in r_order:
            self.invoke_r_script(self.r_dir / fname, tag)

    def run_figures_stage(self) -> None:
        figs = [
            ("make_noaf_flow.R", "fig_flow"),
            ("make_noaf_forest.R", "fig_forest"),
            ("make_noaf_subgroup_forest.R", "fig_subgroup_forest"),
        ]
        for fname, tag in figs:
            self.invoke_figure(self.fig_dir / fname, tag)


def build_parser():
    p = argparse.ArgumentParser(
        description="Run the NOAF reproduction pipeline on local Parquet/CSV files with DuckDB.")
    p.add_argument("--project-root", default=None, help="Package folder; defaults to MIMIC_PROJ or this script's folder.")
    p.add_argument("--config", default=None, help="Optional INI config; defaults to run_noaf_config.ini beside this script.")
    p.add_argument("--data-dir", default=None,
                   help="Folder holding mimiciv_hosp, mimiciv_icu, mimiciv_note, mimiciv_derived and eicu_crd files; env NOAF_DATA_DIR; default ./data.")
    p.add_argument("--rscript", default=None, help="Path to Rscript; env RSCRIPT; otherwise auto-detected.")
    p.add_argument("--dry-run", action="store_true", help="Print planned commands without running them.")
    p.add_argument("--stage", choices=["all", "mimic", "eicu", "r", "figures", "verify"], default="all",
                   help="Run only one stage: all, mimic, eicu, r, figures or verify.")
    p.add_argument("--preflight", action="store_true", help="Check tools, DuckDB and required input files, then exit.")
    p.add_argument("--skip-preflight", action="store_true", help="Skip the automatic preflight checks before running the pipeline (not recommended).")
    p.add_argument("--skip-verify", action="store_true", help="Skip final expected-output verification (debug only).")
    p.add_argument("--overwrite", action="store_true", help="Allow replacing an existing verified results/ directory.")
    return p


def main(argv=None) -> int:
    args = build_parser().parse_args(argv)
    default_root = Path(__file__).resolve().parent
    if default_root.name == "code":
        default_root = default_root.parent
    root = Path(args.project_root or os.environ.get("MIMIC_PROJ") or default_root).resolve()
    cfg_path = Path(args.config).resolve() if args.config else (root / "run_noaf_config.ini")
    if args.config and not cfg_path.is_file():
        print("ERROR: config file not found: {}".format(cfg_path), file=sys.stderr)
        return 1
    config = read_config(cfg_path)
    if cfg_path.is_file():
        print("Config: {}".format(cfg_path))
    try:
        runner = Runner(args, root, config)
        return runner.run()
    except Exception as exc:
        print("ERROR: {}".format(exc), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())