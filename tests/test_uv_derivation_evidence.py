"""Synthetic offline fixtures for the uv evaluation-only diagnostic."""

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/ci/report-uv-derivation-evidence.py"
SHELL = "0" * 32 + "-shell.drv"
UV = "1" * 32 + "-uv-0.13.5.drv"
ALT = "2" * 32 + "-uv-0.13.5.drv"


def graph(candidate=UV, modern=True, extra=None):
    def node(name, deps):
        item = {"name": name, "system": "x86_64-linux", "env": {"SECRET": "never-print-me"}}
        if modern:
            item.update(version=4, inputs={"drvs": deps, "srcs": []})
        else:
            item.update(version=3, inputDrvs=deps)
        return item
    deps = {candidate: ["out"]}
    if extra:
        deps[extra] = ["out"]
    records = {SHELL: node("shell", deps), candidate: node("uv-0.13.5", {})}
    if extra:
        records[extra] = node("uv-0.13.5", {})
    return {"version": 4, "derivations": records} if modern else records


class UvEvidenceTests(unittest.TestCase):
    def call(self, root, template, lock=True):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            paths = [folder / name for name in ("root.json", "template.json", "root.lock", "template.lock")]
            for path, content in zip(paths[:2], [root, template]):
                path.write_text(json.dumps(content), encoding="utf-8")
            paths[2].write_text('{"nodes":{"root":{}}}', encoding="utf-8")
            if lock:
                paths[3].write_text('{"nodes":{"root":{}}}', encoding="utf-8")
            return subprocess.run([sys.executable, str(SCRIPT), "--root-graph", str(paths[0]),
                                   "--template-graph", str(paths[1]), "--root-shell", SHELL,
                                   "--template-shell", SHELL, "--root-lock", str(paths[2]),
                                   "--template-lock", str(paths[3])], capture_output=True, text=True)

    def test_same_version_different_graph_and_redaction(self):
        result = self.call(graph(), graph(ALT, modern=False))
        self.assertEqual(result.returncode, 3, result.stderr)
        report = json.loads(result.stdout)
        self.assertFalse(report["same_candidate"])
        self.assertEqual(report["outcome"], "unknown")
        self.assertEqual(report["root"]["runtime"], "not_run")
        self.assertNotIn("never-print-me", result.stdout)
        self.assertNotIn(UV, result.stdout)

    def test_same_candidate_never_claims_runtime(self):
        result = self.call(graph(), graph(modern=False))
        self.assertEqual(result.returncode, 3)
        self.assertTrue(json.loads(result.stdout)["same_candidate"])

    def test_ambiguous_candidate(self):
        result = self.call(graph(extra=ALT), graph())
        self.assertEqual(result.returncode, 3)
        self.assertIn("ambiguous", result.stdout)

    def test_incomplete_graph(self):
        value = graph()
        del value["derivations"][UV]
        self.assertEqual(self.call(value, graph()).returncode, 3)

    def test_missing_lock_and_wrong_version(self):
        self.assertEqual(self.call(graph(), graph(), lock=False).returncode, 2)
        value = graph()
        value["derivations"][UV]["name"] = "uv-0.13.6"
        self.assertEqual(self.call(value, graph()).returncode, 2)

    def test_unsupported_format(self):
        value = graph()
        value["version"] = 5
        self.assertEqual(self.call(value, graph()).returncode, 2)


if __name__ == "__main__":
    unittest.main()
