# pipeline_selftest.py
# Synthetic-data self-test for the NOAF code package. No database is needed.
# Creates a temporary project, runs the CT report parser on synthetic reports,
# tests the expected-output verifier on synthetic CSVs, and checks flow-count
# conservation in the shipped aggregate expected output.
# Standard library only. ASCII only. Exit code 0 means all checks passed.

import csv
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RESULTS = []


def check(name, ok, detail=""):
    RESULTS.append(bool(ok))
    print("{} | {} | {}".format("PASS" if ok else "FAIL", name, detail), flush=True)


def write_csv(path, header, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(header)
        for row in rows:
            w.writerow(row)


def read_rows(path):
    with open(path, "r", encoding="utf-8", newline="") as fh:
        return {r["stay_id"]: r for r in csv.DictReader(fh)}


def run_py(script, env):
    proc = subprocess.run(
        [sys.executable, str(script)],
        cwd=str(ROOT),
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    return proc.returncode, (proc.stdout or "").strip()


def test_parser(tmp):
    proj = tmp / "parser_case"
    out_dir = proj / "out"
    docs_dir = proj / "docs"
    out_dir.mkdir(parents=True, exist_ok=True)
    docs_dir.mkdir(parents=True, exist_ok=True)
    reports = [
        ("note_id", "stay_id", "body"),
        ("201", "101", "Small left pleural effusion is present."),
        ("202", "102", "No pleural effusion is seen."),
        ("203", "103", "No change in a left nonhemorrhagic simple pleural effusion."),
        ("204", "104", "No pneumothorax is seen, but a trace right pleural effusion is seen."),
        ("205", "105", "Possible small pleural effusion."),
        ("206", "106", "Moderate left pleural effusion."),
    ]
    write_csv(out_dir / "cxr_142_reports_body.csv", reports[0], reports[1:])
    write_csv(
        out_dir / "cxr_142_manual_overrides.csv",
        ["stay_id", "final_pos", "final_size", "final_laterality", "final_uncertain"],
        [["106", "0", "none", "none", "0"]],
    )
    env = dict(os.environ)
    env["MIMIC_PROJ"] = str(proj)
    code, out = run_py(ROOT / "code" / "tools" / "helpers" / "142_parse_ct_reports_v2.py", env)
    check("parser exits 0 on synthetic reports", code == 0, out.splitlines()[-1] if out else "")
    flags_path = out_dir / "cxr_142_report_flags_v2.csv"
    if not flags_path.exists():
        check("parser writes cxr_142_report_flags_v2.csv", False, str(flags_path))
        return
    rows = read_rows(flags_path)
    r101 = rows.get("101", {})
    r102 = rows.get("102", {})
    r103 = rows.get("103", {})
    r104 = rows.get("104", {})
    r105 = rows.get("105", {})
    r106 = rows.get("106", {})
    check("positive report is flagged positive with size and side",
          r101.get("final_pos") == "1" and r101.get("final_size") == "small"
          and r101.get("final_laterality") == "left",
          "stay 101 pos={} size={} lat={}".format(r101.get("final_pos"), r101.get("final_size"), r101.get("final_laterality")))
    check("negated report is flagged negative",
          r102.get("final_pos") == "0" and r102.get("final_size") == "none",
          "stay 102 pos={}".format(r102.get("final_pos")))
    check("stable follow-up wording keeps the effusion positive",
          r103.get("final_pos") == "1", "stay 103 pos={}".format(r103.get("final_pos")))
    check("contrast clause keeps the positive mention and its attributes",
          r104.get("final_pos") == "1" and r104.get("final_laterality") == "right"
          and r104.get("final_size") == "small",
          "stay 104 pos={} lat={} size={}".format(r104.get("final_pos"), r104.get("final_laterality"),
                                                  r104.get("final_size")))
    check("hedged report is flagged uncertain",
          r105.get("final_pos") == "1" and r105.get("final_uncertain") == "1",
          "stay 105 pos={} unc={}".format(r105.get("final_pos"), r105.get("final_uncertain")))
    check("manual override replaces automatic flags",
          r106.get("final_pos") == "0" and r106.get("review_status") == "manual"
          and r106.get("final_size") == "none",
          "stay 106 pos={} status={}".format(r106.get("final_pos"), r106.get("review_status")))


def test_verifier(tmp):
    proj = tmp / "verify_case"
    write_csv(proj / "expected_output" / "sample.csv", ["key", "value"],
              [["a", "1.0"], ["b", "2.5"], ["c", "text"]])
    write_csv(proj / "out" / "sample.csv", ["key", "value"],
              [["c", "text"], ["a", "1.0000000001"], ["b", "2.5000000000"]])
    env = dict(os.environ)
    env["MIMIC_PROJ"] = str(proj)
    code, out = run_py(ROOT / "code" / "tools" / "helpers" / "verify_expected_outputs.py", env)
    check("verifier accepts row reordering and numeric tolerance",
          code == 0 and "VERIFY RESULT: PASS" in out, out.splitlines()[-1] if out else "")
    write_csv(proj / "out" / "sample.csv", ["key", "value"],
              [["a", "1.0"], ["b", "9.9"], ["c", "text"]])
    code, out = run_py(ROOT / "code" / "tools" / "helpers" / "verify_expected_outputs.py", env)
    check("verifier rejects a numeric mismatch",
          code != 0 and "VERIFY RESULT: FAIL" in out, out.splitlines()[-1] if out else "")


def test_duckdb_loader(tmp):
    try:
        import duckdb  # noqa: F401
        import importlib.util
        import configparser
    except Exception as exc:
        print("SKIP | DuckDB file loader | {}".format(exc), flush=True)
        return
    sys.path.insert(0, str(ROOT / "code"))
    import run_noaf_all as rna
    data = tmp / "data_case"
    alias = {
        "mimiciv_hosp": "hosp", "mimiciv_icu": "icu", "mimiciv_note": "note",
        "mimiciv_derived": "derived",
    }
    for schema, table in rna.MIMIC_REQUIRED_TABLES:
        folder = data / alias.get(schema, schema)
        folder.mkdir(parents=True, exist_ok=True)
        (folder / (table + ".csv")).write_text("x\n1\n2\n", encoding="ascii")
    args = rna.build_parser().parse_args(["--stage", "mimic", "--data-dir", str(data)])
    runner = rna.Runner(args, ROOT, configparser.ConfigParser())
    try:
        runner.prepare_duckdb(rna.MIMIC_REQUIRED_TABLES)
        n = runner.con.execute("SELECT COUNT(*) FROM mimiciv_hosp.admissions").fetchone()[0]
        check("DuckDB loader accepts schema aliases and CSV files", n == 2, "rows={}".format(n))
        check("DuckDB loader reports engine version", bool(runner.duckdb_version),
              runner.duckdb_version)
    except Exception as exc:
        check("DuckDB loader accepts schema aliases and CSV files", False, str(exc)[:160])
    finally:
        if runner.con is not None:
            runner.con.close()
    args2 = rna.build_parser().parse_args(["--stage", "mimic", "--data-dir", str(tmp / "nope")])
    runner2 = rna.Runner(args2, ROOT, configparser.ConfigParser())
    try:
        runner2.prepare_duckdb(rna.MIMIC_REQUIRED_TABLES)
        check("DuckDB loader rejects a missing data folder", False, "no error")
    except RuntimeError as exc:
        check("DuckDB loader rejects a missing data folder", "Missing required input tables" in str(exc),
              str(exc).splitlines()[0][:120])


def test_expected_contracts():
    exp_dir = ROOT / "expected_output"
    files = sorted(p.name for p in exp_dir.glob("*.csv"))
    check("shipped expected_output has 30 aggregate CSV files", len(files) == 30, "{} files".format(len(files)))
    banned = {"subject_id", "stay_id", "hadm_id", "note_id", "patientunitstayid"}
    bad_headers = []
    for p in sorted(exp_dir.glob("*.csv")):
        with open(p, "r", encoding="utf-8", newline="") as fh:
            header = next(csv.reader(fh), [])
        low = {c.strip().lower() for c in header}
        if low & banned:
            bad_headers.append(p.name)
    check("expected_output files contain no row identifiers", not bad_headers, ", ".join(bad_headers))

    counts = {}
    with open(exp_dir / "cxr_217_noaf_flow_counts.csv", "r", encoding="utf-8", newline="") as fh:
        for row in csv.DictReader(fh):
            counts[row["key"]] = int(row["value"])
    c = counts
    checks = [
        ("first ICU adult source total equals 65,366", c.get("first_icu_adult_n") == 65366),
        ("CT cohort is a subset of first ICU adults", c["ct_cohort_outcomes_n"] <= c["first_icu_adult_n"]),
        ("ct cohort minus ESRD equals gate", c["ct_cohort_outcomes_n"] - c["excluded_esrd_rrt_n"] == c["gate_n"]),
        ("gate equals prior AF plus free of prior AF", c["excluded_prior_af_n"] + c["no_prior_af_n"] == c["gate_n"]),
        ("free of prior AF minus missing covariates equals analytic",
         c["no_prior_af_n"] - c["excluded_missing_cov_n"] == c["analytic_n"]),
        ("exposed plus unexposed equals patients free of prior AF",
         c["exposed_n"] + c["unexposed_n"] == c["no_prior_af_n"]),
        ("complete-case arms sum to analytic", c["complete_exposed_n"] + c["complete_unexposed_n"] == c["analytic_n"]),
        ("total events equal arm events", c["exposed_events"] + c["unexposed_events"] == c["total_noaf_events"]),
        ("complete-case events equal complete arm events",
         c["complete_exposed_events"] + c["complete_unexposed_events"] == c["complete_noaf_events"]),
    ]
    for name, ok in checks:
        check("flow counts: " + name, ok)


def find_rscript():
    env = os.environ.get("RSCRIPT")
    if env and Path(env).is_file():
        return env
    found = shutil.which("Rscript")
    if found:
        return found
    base = Path("C:/Program Files/R")
    if base.is_dir():
        for p in sorted(base.glob("*/bin/Rscript.exe")):
            if p.is_file():
                return str(p)
    return None


def test_r_selftest():
    rscript = find_rscript()
    if not rscript:
        print("SKIP | R synthetic statistical selftest | Rscript not found", flush=True)
        return
    env = dict(os.environ)
    env["MIMIC_PROJ"] = str(ROOT)
    proc = subprocess.run(
        [rscript, str(ROOT / "code" / "tests" / "r_selftest.R")],
        cwd=str(ROOT),
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    out = (proc.stdout or "").strip()
    last = out.splitlines()[-1] if out else ""
    check("R synthetic statistical selftest",
          proc.returncode == 0 and "passed" in last, last)


def main():
    t0 = time.time()
    tmp = Path(tempfile.mkdtemp(prefix="noaf_selftest_"))
    try:
        test_parser(tmp)
        test_verifier(tmp)
        test_duckdb_loader(tmp)
        test_expected_contracts()
        test_r_selftest()
    finally:
        if os.environ.get("NOAF_KEEP"):
            print("kept", str(tmp))
        else:
            shutil.rmtree(str(tmp), ignore_errors=True)
    print("{}/{} passed ({:.1f} s)".format(sum(RESULTS), len(RESULTS), time.time() - t0))
    sys.exit(0 if all(RESULTS) else 1)


if __name__ == "__main__":
    main()