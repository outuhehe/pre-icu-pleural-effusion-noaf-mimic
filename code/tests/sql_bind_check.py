# sql_bind_check.py
# Offline binding check for the NOAF package. No database or patient data is
# needed for the default mode. Verifies that every SQL, R, figure and Python
# script invoked by the master pipeline exists, that SQL files are ASCII, that
# referenced schemas have a known prefix, and that every expected_output CSV is
# named by package code. With --live --data-dir <dir>, creates zero-row DuckDB
# views over the local data files, executes both SQL chains inside a rolled-back
# transaction and checks that every statement binds.
# ASCII only. Exit code 0 means all checks passed.

import argparse
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RESULTS = []


def check(name, ok, detail=""):
    RESULTS.append(bool(ok))
    print("{} | {} | {}".format("PASS" if ok else "FAIL", name, detail), flush=True)


def read_text(path):
    return path.read_text(encoding="utf-8", errors="replace")


def stage_sql(runner, start_name, end_name):
    start = runner.index("def " + start_name)
    end = runner.index("def " + end_name)
    block = runner[start:end]
    return re.findall(r'execute_sql_file\(\s*"([^"]+\.sql)"', block)


def live_check(opts):
    try:
        import duckdb
    except Exception as exc:
        check("live: duckdb package available", False, str(exc))
        return
    sys.path.insert(0, str(ROOT / "code"))
    import run_noaf_all as rna
    if not opts.data_dir:
        check("live: --data-dir supplied", False, "pass --data-dir <dir>")
        return
    args = rna.build_parser().parse_args(["--data-dir", opts.data_dir])
    runner = rna.Runner(args, ROOT, rna.configparser.ConfigParser())
    runner.con = duckdb.connect(":memory:")
    all_required = list(rna.MIMIC_REQUIRED_TABLES) + list(rna.EICU_REQUIRED_TABLES)
    seen = set()
    made = 0
    missing = []
    for schema, table in all_required:
        if (schema, table) in seen:
            continue
        seen.add((schema, table))
        src = runner.table_source(schema, table)
        if src is None:
            missing.append(schema + "." + table)
            continue
        kind, path = src
        esc = path.replace("'", "''")
        if kind == "parquet":
            reader = "read_parquet('{}', union_by_name=true)".format(esc)
        else:
            reader = "read_csv_auto('{}', header=true, union_by_name=true)".format(esc)
        runner.con.execute("CREATE SCHEMA IF NOT EXISTS " + schema)
        runner.con.execute(
            "CREATE VIEW {}.{} AS SELECT * FROM {} LIMIT 0".format(schema, table, reader))
        made += 1
    check("live: required data tables found", not missing, ", ".join(missing[:8]))
    if missing:
        runner.con.close()
        return
    check("live: zero-row DuckDB views created", made > 0, "{} views".format(made))

    runner_dry = read_text(ROOT / "code" / "run_noaf_all.py")
    mimic_names = stage_sql(runner_dry, "run_mimic_stage", "run_eicu_stage")
    eicu_names = stage_sql(runner_dry, "run_eicu_stage", "run_r_stage")
    for label, names in (("mimic", mimic_names), ("eicu", eicu_names)):
        runner.con.execute("BEGIN")
        ok = True
        detail = ""
        executed = 0
        try:
            for name in names:
                text = read_text(ROOT / "code" / "sql" / name)
                for stmt in rna.split_sql(text):
                    runner.con.execute(stmt)
                    executed += 1
        except Exception as exc:
            ok = False
            detail = "{}: {}".format(name, str(exc)[:200])
        finally:
            try:
                runner.con.execute("ROLLBACK")
            except Exception:
                pass
        check("live: {} SQL chain binds in DuckDB ({} scripts, {} statements)".format(
            label, len(names), executed), ok and len(names) > 0, detail)
    runner.con.close()


def main():
    ap = argparse.ArgumentParser(
        description="Static and optional live DuckDB SQL binding checks for the NOAF package.")
    ap.add_argument("--live", action="store_true",
                    help="Bind both SQL chains in DuckDB against zero-row views of local data files.")
    ap.add_argument("--data-dir", default=None,
                    help="Local folder with Parquet/CSV data files (used with --live).")
    opts = ap.parse_args()
    t0 = time.time()
    runner = read_text(ROOT / "code" / "run_noaf_all.py")

    sql_calls = re.findall(r'execute_sql_file\(\s*"([^"]+\.sql)"', runner)
    check("runner SQL invocations found", len(sql_calls) >= 10, "{} scripts".format(len(sql_calls)))
    for name in sql_calls:
        p = ROOT / "code" / "sql" / name
        check("SQL file exists: " + name, p.is_file() and p.stat().st_size > 0,
              "{} bytes".format(p.stat().st_size if p.exists() else 0))

    r_block = re.search(r"r_order\s*=\s*\[(.*?)\]", runner, re.S)
    r_names = re.findall(r'"([^"]+\.R)"', r_block.group(1)) if r_block else []
    check("runner R analysis order found", len(r_names) >= 10, "{} scripts".format(len(r_names)))
    for name in r_names:
        p = ROOT / "code" / "R" / name
        check("R file exists: " + name, p.is_file() and p.stat().st_size > 0,
              "{} bytes".format(p.stat().st_size if p.exists() else 0))

    fig_block = re.search(r"figs\s*=\s*\[(.*?)\]", runner, re.S)
    fig_names = re.findall(r'"([^"]+\.R)"', fig_block.group(1)) if fig_block else []
    check("runner figure order found", len(fig_names) >= 3, "{} scripts".format(len(fig_names)))
    for name in fig_names:
        p = ROOT / "code" / "figures" / name
        check("figure file exists: " + name, p.is_file() and p.stat().st_size > 0,
              "{} bytes".format(p.stat().st_size if p.exists() else 0))

    py_names = set()
    for name in ("142_parse_ct_reports_v2.py", "verify_expected_outputs.py"):
        py_names.add(name)
    for name in sorted(py_names):
        p = ROOT / "code" / "tools" / "helpers" / name
        check("Python file exists: " + name, p.is_file() and p.stat().st_size > 0,
              "{} bytes".format(p.stat().st_size if p.exists() else 0))

    sql_all = sorted((ROOT / "code" / "sql").glob("*.sql"))
    non_ascii = []
    for p in sql_all:
        try:
            p.read_bytes().decode("ascii")
        except UnicodeDecodeError:
            non_ascii.append(p.name)
    check("all SQL files are ASCII", not non_ascii, ", ".join(non_ascii))

    allowed = ("mimiciv_", "eicu_", "eicu_crd", "work_cxr", "pg_catalog")
    bad_schema = []
    token = re.compile(r"\b(?:from|join|into|update|table)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\.", re.I)
    for p in sql_all:
        text = read_text(p)
        text = "\n".join(line.split("--", 1)[0] for line in text.splitlines())
        for m in token.finditer(text):
            schema = m.group(1).lower()
            if not schema.startswith(allowed):
                bad_schema.append("{}:{}".format(p.name, m.group(1)))
    check("SQL schema references use known prefixes", not bad_schema, ", ".join(bad_schema[:8]))

    exp = sorted(p.name for p in (ROOT / "expected_output").glob("*.csv"))
    corpus_parts = [runner]
    for folder in ("code/sql", "code/R", "code/figures", "code/tools/helpers"):
        for p in sorted((ROOT / folder).glob("*")):
            if p.is_file():
                corpus_parts.append(read_text(p))
    corpus = "\n".join(corpus_parts)
    missing_refs = [name for name in exp if name not in corpus]
    check("every expected_output CSV is named by package code", not missing_refs, ", ".join(missing_refs))
    check("expected_output has 28 aggregate CSV files", len(exp) == 28, "{} files".format(len(exp)))

    if opts.live:
        live_check(opts)

    print("{}/{} passed ({:.1f} s)".format(sum(RESULTS), len(RESULTS), time.time() - t0))
    sys.exit(0 if all(RESULTS) else 1)


if __name__ == "__main__":
    main()