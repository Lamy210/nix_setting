"""Offline CLI regression checks for GitHub Actions timing summary."""

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "ci" / "report-workflow-timings.py"


def job(job_id, name="macos-stable (macos-15, /Applications/Xcode_26.3.app/Contents/Developer)", conclusion="success"):
    return {
        "id": job_id,
        "name": name,
        "status": "completed",
        "conclusion": conclusion,
        "created_at": "2026-10-22T15:00:00Z",
        "started_at": "2026-10-22T15:01:00Z",
        "completed_at": "2026-10-22T15:03:00Z",
        "steps": [{"name": "build macos home-manager", "conclusion": "success", "started_at": "2026-10-22T15:01:20Z", "completed_at": "2026-10-22T15:02:30Z"}],
    }


class TimingReportTests(unittest.TestCase):
    def call(self, *groups):
        with tempfile.TemporaryDirectory() as root:
            paths = []
            for idx, group in enumerate(groups):
                path = Path(root) / f"{idx}.json"
                path.write_text(json.dumps({"jobs": group}), encoding="utf-8")
                paths.append(str(path))
            return subprocess.run([sys.executable, str(SCRIPT), *paths], text=True, capture_output=True, check=False)

    def test_success_duration_and_home_manager_step(self):
        result = self.call([job(1)])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("| 1 | 0 | 0 | 0 | 1m 00s / 1m 00s | 2m 00s / 2m 00s | 1m 10s / 1m 10s |", result.stdout)

    def test_cancelled_pending_failed_excluded(self):
        cancelled = job(1, conclusion="cancelled")
        pending = job(2)
        pending["status"] = "queued"
        pending["conclusion"] = None
        failed = job(3, conclusion="failure")
        result = self.call([cancelled, pending, failed])
        self.assertEqual(result.returncode, 0)
        self.assertIn("| 0 | 1 | 1 | 1 | — / —", result.stdout)

    def test_other_jobs_ignored_and_duplicates_deduplicated(self):
        result = self.call([job(1), job(9, name="rust-check")], [job(1)])
        self.assertEqual(result.returncode, 0)
        self.assertIn("| 1 | 0 | 0 | 0 |", result.stdout)
        self.assertNotIn("rust-check", result.stdout)

    def test_release_artifact_has_no_home_manager(self):
        run = job(4, name="release-artifact-check")
        run["steps"] = []
        result = self.call([run])
        self.assertEqual(result.returncode, 0)
        self.assertIn("release-artifact-check", result.stdout)
        self.assertIn("| — / — |", result.stdout)

    def test_pending_snapshot_followed_by_success_wins(self):
        pending = job(12)
        pending.update(status="queued", conclusion=None, started_at=None, completed_at=None, steps=None)
        result = self.call([pending], [job(12)])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("| 1 | 0 | 0 | 0 | 1m 00s / 1m 00s |", result.stdout)

    def test_success_snapshot_followed_by_pending_does_not_regress(self):
        pending = job(12)
        pending.update(status="queued", conclusion=None, started_at=None, completed_at=None, steps=None)
        result = self.call([job(12)], [pending])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("| 1 | 0 | 0 | 0 | 1m 00s / 1m 00s |", result.stdout)

    def test_inconsistent_completed_snapshots_fail_closed(self):
        other = job(12)
        other["completed_at"] = "2026-10-22T15:04:00Z"
        result = self.call([job(12)], [other])
        self.assertEqual(result.returncode, 2)
        self.assertIn("conflicting completed snapshots", result.stderr)

    def test_duplicate_completed_prefers_snapshot_with_step_details(self):
        without_steps = job(12)
        without_steps["steps"] = None
        result = self.call([without_steps], [job(12)])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("1m 10s / 1m 10s", result.stdout)

    def test_successful_job_with_null_steps_is_supported(self):
        without_steps = job(12)
        without_steps["steps"] = None
        result = self.call([without_steps])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("| 1 | 0 | 0 | 0 |", result.stdout)
        self.assertIn("| — / — |", result.stdout)

    def test_invalid_steps_record_fails_with_input_error(self):
        bad = job(12)
        bad["steps"] = "not-a-list"
        result = self.call([bad])
        self.assertEqual(result.returncode, 2)
        self.assertIn("expected a steps array", result.stderr)

    def test_negative_duration_fails_closed(self):
        run = job(1)
        run["started_at"] = "2026-10-22T14:59:00Z"
        result = self.call([run])
        self.assertEqual(result.returncode, 2)
        self.assertIn("negative", result.stderr)

    def test_missing_date_fails_closed(self):
        run = job(1)
        del run["started_at"]
        result = self.call([run])
        self.assertEqual(result.returncode, 2)
        self.assertIn("missing", result.stderr)

    def test_invalid_job_document_fails_closed(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "bad.json"
            path.write_text('[]', encoding='utf-8')
            result = subprocess.run([sys.executable, str(SCRIPT), str(path)], text=True, capture_output=True, check=False)
            self.assertEqual(result.returncode, 2)
            self.assertIn("expected GitHub jobs", result.stderr)



class RunEvidenceTests(unittest.TestCase):
    def evidence(self):
        run = {"id": 41, "attempt": 2, "workflow_revision": "fixture-revision",
               "created_at": "2026-10-22T15:00:00Z", "status": "completed",
               "conclusion": "success"}
        names = ["rust-quality", "rust-build-smoke", "rust-check", "ci-required"]
        jobs = [job(i + 1, name=name) for i, name in enumerate(names)]
        for item in jobs:
            item.update(run_id=41, run_attempt=2, app_id=15368)
        jobs[-1]["completed_at"] = "2026-10-22T15:05:00Z"
        return {"run": run, "jobs": jobs, "jobs_complete": True,
                "expected_job_count": 4,
                "required_snapshot": {"source": "synthetic fixture", "run_id": 41,
                                      "run_attempt": 2, "contexts": [
                                          {"name": "rust-check", "app_id": 15368}]}}

    def call_evidence(self, evidence):
        script = SCRIPT.with_name("report-run-timing-evidence.py")
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "evidence.json"
            path.write_text(json.dumps(evidence), encoding="utf-8")
            return subprocess.run([sys.executable, str(script), str(path)],
                                  text=True, capture_output=True, check=False)

    def test_gate_candidate_and_runner_time_are_separate(self):
        result = self.call_evidence(self.evidence())
        self.assertEqual(result.returncode, 0, result.stderr)
        data = json.loads(result.stdout)
        self.assertEqual(data["server_required_gate_seconds"], 180)
        self.assertEqual(data["candidate_gate_seconds"], 300)
        self.assertEqual(data["rust_runner_seconds"], 360)
        self.assertEqual(data["workflow_runner_seconds"], 600)
        self.assertEqual(data["adoption_decision"], "not_evaluated")

    def test_unknown_protection_does_not_substitute_candidate(self):
        evidence = self.evidence()
        evidence.pop("required_snapshot")
        data = json.loads(self.call_evidence(evidence).stdout)
        self.assertIsNone(data["server_required_gate_seconds"])
        self.assertEqual(data["candidate_gate_seconds"], 300)

    def test_wrong_app_and_incomplete_job_set(self):
        evidence = self.evidence()
        evidence["required_snapshot"]["contexts"][0]["app_id"] = 7
        self.assertIsNone(json.loads(self.call_evidence(evidence).stdout)["server_required_gate_seconds"])
        evidence["expected_job_count"] = 5
        data = json.loads(self.call_evidence(evidence).stdout)
        self.assertIsNone(data["workflow_runner_seconds"])
        self.assertIsNone(data["candidate_gate_seconds"])

    def test_duplicate_and_mixed_attempt_rejected(self):
        evidence = self.evidence()
        evidence["jobs"].append(evidence["jobs"][0])
        self.assertEqual(self.call_evidence(evidence).returncode, 2)
        evidence = self.evidence()
        evidence["jobs"][0]["run_attempt"] = 1
        self.assertEqual(self.call_evidence(evidence).returncode, 2)

    def test_failed_run_is_not_a_successful_sample(self):
        evidence = self.evidence()
        evidence["jobs"][0]["conclusion"] = "failure"
        evidence["run"]["conclusion"] = "failure"
        data = json.loads(self.call_evidence(evidence).stdout)
        self.assertEqual(data["job_conclusions"]["failure"], 1)
        self.assertIsNone(data["workflow_runner_seconds"])
        self.assertIsNone(data["server_required_gate_seconds"])


    def with_dag(self):
        evidence = self.evidence()
        evidence["jobs"][2].update(started_at="2026-10-22T15:03:00Z",
                                   completed_at="2026-10-22T15:04:00Z")
        evidence["jobs"][3].update(started_at="2026-10-22T15:04:00Z")
        evidence["dag_snapshot"] = {"run_id": 41, "run_attempt": 2,
                                    "workflow_revision": "fixture-revision",
                                    "complete": True, "jobs": [
                                        {"id": 1, "needs": []},
                                        {"id": 2, "needs": []},
                                        {"id": 3, "needs": [1, 2]},
                                        {"id": 4, "needs": [3]}]}
        return evidence

    def test_execution_path_excludes_parallel_sum_and_wait(self):
        result = self.call_evidence(self.with_dag())
        self.assertEqual(result.returncode, 0, result.stderr)
        report = json.loads(result.stdout)
        self.assertEqual(report["execution_only_dag_seconds"], 240)
        self.assertEqual(report["workflow_runner_seconds"], 360)
        self.assertEqual(report["candidate_gate_seconds"], 300)

    def test_incomplete_graph_is_unknown(self):
        evidence = self.with_dag()
        evidence["dag_snapshot"]["complete"] = False
        self.assertIsNone(json.loads(self.call_evidence(evidence).stdout)["execution_only_dag_seconds"])

    def test_graph_coverage_and_identity_rejected(self):
        evidence = self.with_dag()
        evidence["dag_snapshot"]["jobs"].pop()
        self.assertEqual(self.call_evidence(evidence).returncode, 2)
        evidence = self.with_dag()
        evidence["dag_snapshot"]["run_attempt"] = 1
        self.assertEqual(self.call_evidence(evidence).returncode, 2)

    def test_graph_invalid_dependencies_rejected(self):
        for needs in ([99], [1, 1], [3], [True], [4]):
            with self.subTest(needs=needs):
                evidence = self.with_dag()
                evidence["dag_snapshot"]["jobs"][2]["needs"] = needs
                self.assertEqual(self.call_evidence(evidence).returncode, 2)

    def test_zero_duration_cycle_rejected(self):
        evidence = self.with_dag()
        for item in evidence["jobs"]:
            item.update(started_at="2026-10-22T15:01:00Z",
                        completed_at="2026-10-22T15:01:00Z")
        evidence["dag_snapshot"]["jobs"][0]["needs"] = [4]
        self.assertEqual(self.call_evidence(evidence).returncode, 2)

    def test_invalid_status_and_boolean_attempt_rejected(self):
        evidence = self.evidence()
        evidence["jobs"][0]["status"] = "typo"
        self.assertEqual(self.call_evidence(evidence).returncode, 2)
        evidence = self.evidence()
        evidence["run"]["attempt"] = 1
        for item in evidence["jobs"]:
            item["run_attempt"] = True
        self.assertEqual(self.call_evidence(evidence).returncode, 2)

    def test_required_candidate_not_reported_as_nonrequired(self):
        evidence = self.evidence()
        evidence["required_snapshot"]["contexts"].append(
            {"name": "ci-required", "app_id": 15368})
        report = json.loads(self.call_evidence(evidence).stdout)
        self.assertEqual(report["server_required_gate_seconds"], 300)
        self.assertEqual(report["candidate_gate_required_status"], "required")
        self.assertIsNone(report["candidate_gate_seconds"])


if __name__ == "__main__":
    unittest.main()
