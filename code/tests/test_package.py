# test_package.py
# Standard-library package checks; no database connection is required.
# Run from the repository root: python3 -m unittest discover -s code/tests -v
# ASCII only.

import csv
import importlib.util
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXPECTED_COUNT = 28
RUNTIME_DIRS = ("out/", "results/", "logs/", "data/", ".git/", "__pycache__/")


def is_runtime(rel):
    if rel == "Rplots.pdf":
        return True
    if rel.startswith(RUNTIME_DIRS):
        return True
    return "/__pycache__/" in ("/" + rel)


def load_module(rel_path):
    path = ROOT / rel_path
    spec = importlib.util.spec_from_file_location("noaf_pkg_mod", str(path))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class PackageTests(unittest.TestCase):
    def test_required_files_exist(self):
        required = [
            "README.md", "ANALYSIS_PLAN.md", "code/run_noaf_all.py",
            "Dockerfile", "docs/DATA_SETUP.md", "docs/DERIVED_CONCEPTS.md",
            "docs/VERSIONS.md", "docs/cxr_142_manual_overrides.csv",
            "code/tools/helpers/142_parse_ct_reports_v2.py", "code/tools/helpers/verify_expected_outputs.py",
            "code/sql/217_noaf_flow_counts.sql", "code/sql/218_eicu_noaf_assert.sql",
            "code/tests/test_package.py", "code/tests/pipeline_selftest.py",
            "code/tests/sql_bind_check.py", "code/tests/r_selftest.R", ".gitignore",
            "environment/requirements-analysis.txt",
            "environment/README.md",
        ]
        for rel in required:
            self.assertTrue((ROOT / rel).is_file(), rel)

    def test_manifest_matches_files(self):
        manifest = ROOT / "MANIFEST.csv"
        self.assertTrue(manifest.is_file())
        with manifest.open("r", newline="", encoding="ascii") as fh:
            rows = list(csv.DictReader(fh))
        listed = set()
        for row in rows:
            folder = row["folder"].strip()
            name = row["file"].strip()
            rel = name if folder == "root" else folder + "/" + name
            listed.add(rel)
            self.assertTrue((ROOT / rel).is_file(), rel)
        actual = set()
        for path in ROOT.rglob("*"):
            if path.is_file():
                rel = path.relative_to(ROOT).as_posix()
                if rel != "MANIFEST.csv" and not is_runtime(rel):
                    actual.add(rel)
        self.assertEqual(listed, actual)

    def test_expected_output_count_and_uniqueness(self):
        exp = ROOT / "expected_output"
        files = sorted(p for p in exp.iterdir() if p.suffix.lower() == ".csv")
        self.assertEqual(len(files), EXPECTED_COUNT)
        hashes = {}
        for path in files:
            digest = path.read_bytes()
            self.assertNotIn(digest, hashes, "duplicate output: " + path.name)
            hashes[digest] = path.name

    def test_expected_outputs_have_no_row_identifiers(self):
        bad_ids = {"subject_id", "stay_id", "hadm_id", "note_id",
                   "patientunitstayid", "patienthealthsystemstayid", "hospitalid"}
        for path in sorted((ROOT / "expected_output").glob("*.csv")):
            with path.open("r", newline="", encoding="utf-8-sig") as fh:
                header = next(csv.reader(fh), [])
            lowered = {h.strip().lower() for h in header}
            self.assertFalse(lowered & bad_ids, path.name)

    def test_all_files_are_ascii(self):
        bad = []
        for path in ROOT.rglob("*"):
            if not path.is_file():
                continue
            rel = path.relative_to(ROOT).as_posix()
            if is_runtime(rel):
                continue
            try:
                path.read_bytes().decode("ascii")
            except UnicodeDecodeError:
                bad.append(rel)
        self.assertEqual(bad, [], "non-ASCII files: " + ", ".join(bad))

    def test_no_author_absolute_paths(self):
        patterns = ["C:\\\\Users\\\\", "/Users/", "/home/"]
        hits = []
        for path in ROOT.rglob("*"):
            if not path.is_file() or path.name == "renv.lock":
                continue
            rel = path.relative_to(ROOT).as_posix()
            if is_runtime(rel) or rel.startswith("expected_output/") or rel == "code/tests/test_package.py":
                continue
            text = path.read_bytes().decode("utf-8", errors="ignore")
            for pat in patterns:
                if pat in text:
                    hits.append(rel + ":" + pat)
        self.assertEqual(hits, [])

    def test_verifier_helpers(self):
        mod = load_module("code/tools/helpers/verify_expected_outputs.py")
        self.assertTrue(mod.cell_equal("1.0", "1.0000000001"))
        self.assertFalse(mod.cell_equal("1.0", "1.1"))
        self.assertEqual(mod.row_key(["2", "a"]), mod.row_key(["2.0", "a"]))
        self.assertNotEqual(mod.row_key(["2", "a"]), mod.row_key(["1", "a"]))

    def test_all_python_files_compile(self):
        bad = []
        for path in sorted(ROOT.rglob("*.py")):
            try:
                compile(path.read_text(encoding="ascii"), str(path), "exec")
            except Exception as exc:
                bad.append(path.relative_to(ROOT).as_posix() + ": " + str(exc))
        self.assertEqual(bad, [])

    def test_runner_log_helpers(self):
        import configparser
        import tempfile
        mod = load_module("code/run_noaf_all.py")
        args = mod.build_parser().parse_args([])
        runner = mod.Runner(args, ROOT, configparser.ConfigParser())
        with tempfile.TemporaryDirectory() as tmp:
            runner.log_dir = Path(tmp)
            runner.append_run_log("START test")
            runner.log_timing("step_a", 1.25)
            runner.log_timing("step_b", 0.5)
            run_log = (Path(tmp) / "run.log").read_text(encoding="ascii")
            timings = (Path(tmp) / "timings.csv").read_text(encoding="ascii")
        self.assertEqual(run_log, "START test\n")
        self.assertEqual(timings, "tag,seconds\nstep_a,1.250\nstep_b,0.500\n")

    def test_runner_results_and_summary(self):
        import configparser
        import hashlib
        import json
        import tempfile
        mod = load_module("code/run_noaf_all.py")
        args = mod.build_parser().parse_args([])
        runner = mod.Runner(args, ROOT, configparser.ConfigParser())
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_dir = root / "out"
            exp_dir = root / "expected_output"
            log_dir = root / "logs"
            for d in (out_dir, exp_dir, log_dir):
                d.mkdir()
            payload = b"a,b\n1,2\n"
            (exp_dir / "sample.csv").write_bytes(payload)
            (out_dir / "sample.csv").write_bytes(payload)
            runner.root = root
            runner.out_dir = out_dir
            runner.expected_dir = exp_dir
            runner.results_dir = root / "results"
            runner.log_dir = log_dir
            runner.stage = "verify"
            runner.collect_results()
            self.assertEqual((runner.results_dir / "sample.csv").read_bytes(), payload)
            runner.write_run_summary(True)
            summary = json.loads((log_dir / "run_summary.json").read_text(encoding="ascii"))
            self.assertEqual(summary["status"], "PASS")
            self.assertEqual(summary["stage"], "verify")
            self.assertEqual(summary["results_dir"], "results")
            self.assertEqual(len(summary["results"]), 1)
            item = summary["results"][0]
            self.assertEqual(item["file"], "sample.csv")
            self.assertEqual(item["bytes"], len(payload))
            self.assertEqual(item["sha256"], hashlib.sha256(payload).hexdigest())

    def test_help_lists_preflight(self):
        proc = subprocess.run(
            [sys.executable, str(ROOT / "code" / "run_noaf_all.py"), "--help"],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, cwd=str(ROOT),
        )
        self.assertEqual(proc.returncode, 0)
        self.assertIn("--preflight", proc.stdout)
        self.assertIn("--dry-run", proc.stdout)
        self.assertIn("--stage", proc.stdout)
        self.assertIn("--overwrite", proc.stdout)

    def test_stage_verify_dry_run(self):
        proc = subprocess.run(
            [sys.executable, str(ROOT / "code" / "run_noaf_all.py"),
             "--project-root", str(ROOT), "--stage", "verify", "--dry-run"],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, cwd=str(ROOT),
        )
        self.assertEqual(proc.returncode, 0, proc.stdout)
        self.assertIn("Stage: verify", proc.stdout)

    def test_overwrite_gate_blocks_existing_results(self):
        import configparser
        import tempfile
        mod = load_module("code/run_noaf_all.py")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            res = root / "results"
            res.mkdir()
            (res / "run_summary.json").write_text("{}", encoding="ascii")
            args = mod.build_parser().parse_args(["--stage", "all"])
            runner = mod.Runner(args, root, configparser.ConfigParser())
            with self.assertRaises(RuntimeError):
                runner.check_overwrite_gate()
            args2 = mod.build_parser().parse_args(["--stage", "all", "--overwrite"])
            runner2 = mod.Runner(args2, root, configparser.ConfigParser())
            runner2.check_overwrite_gate()


if __name__ == "__main__":
    unittest.main()