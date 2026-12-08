#!/usr/bin/env python3
"""Offline diagnostic for one normalized Actions run; never an adoption verdict."""

import argparse
from datetime import datetime
import json
from pathlib import Path
import sys


def instant(value):
    if not isinstance(value, str):
        raise ValueError("timestamp missing")
    parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if parsed.tzinfo is None or parsed.utcoffset() is None:
        raise ValueError("timestamp must include timezone")
    return parsed


def positive_int(value):
    return type(value) is int and value > 0


def summarize(evidence):
    if not isinstance(evidence, dict):
        raise ValueError("expected evidence object")
    run = evidence.get("run")
    jobs = evidence.get("jobs")
    if not isinstance(run, dict) or not isinstance(jobs, list):
        raise ValueError("expected run object and jobs list")
    if not positive_int(run.get("id")) or not positive_int(run.get("attempt")):
        raise ValueError("invalid run identity")
    if not isinstance(run.get("workflow_revision"), str) or not run["workflow_revision"].strip():
        raise ValueError("missing workflow revision")
    created = instant(run.get("created_at"))
    seen = set()
    by_name = {}
    durations = []
    counts = {}
    for job in jobs:
        if not isinstance(job, dict) or not positive_int(job.get("id")):
            raise ValueError("invalid job identity")
        if job["id"] in seen:
            raise ValueError("duplicate job identity")
        seen.add(job["id"])
        if job.get("run_id") != run["id"] or job.get("run_attempt") != run["attempt"]:
            raise ValueError("mixed run or attempt")
        name = job.get("name")
        if not isinstance(name, str) or not name:
            raise ValueError("invalid job name")
        conclusion = job.get("conclusion") if job.get("status") == "completed" else "pending"
        if conclusion not in ("success", "failure", "cancelled", "skipped", "neutral", "timed_out", "action_required", "stale", "startup_failure", "pending"):
            raise ValueError("unknown job conclusion")
        counts[conclusion] = counts.get(conclusion, 0) + 1
        by_name.setdefault(name, []).append(job)
        if conclusion == "success":
            start = instant(job.get("started_at"))
            end = instant(job.get("completed_at"))
            if not created <= start <= end:
                raise ValueError("inconsistent job timestamps")
            durations.append((name, (end - start).total_seconds()))

    def elapsed(name, app_id=None):
        matches = by_name.get(name, [])
        if len(matches) != 1:
            return None
        job = matches[0]
        if job.get("status") != "completed" or job.get("conclusion") != "success":
            return None
        if app_id is not None and job.get("app_id") != app_id:
            return None
        return (instant(job["completed_at"]) - created).total_seconds()

    complete = (evidence.get("jobs_complete") is True
                and positive_int(evidence.get("expected_job_count"))
                and evidence["expected_job_count"] == len(jobs)
                and run.get("status") == "completed"
                and run.get("conclusion") == "success"
                and counts == {"success": len(jobs)})
    required = evidence.get("required_snapshot")
    gate = None
    if (complete and isinstance(required, dict)
            and required.get("run_id") == run["id"]
            and required.get("run_attempt") == run["attempt"]
            and isinstance(required.get("source"), str)
            and required["source"].strip()
            and isinstance(required.get("contexts"), list)
            and required["contexts"]):
        contexts = required["contexts"]
        if any(not isinstance(c, dict) or not isinstance(c.get("name"), str)
               or not c["name"] or not positive_int(c.get("app_id")) for c in contexts):
            raise ValueError("invalid required context snapshot")
        if len({c["name"] for c in contexts}) != len(contexts):
            raise ValueError("duplicate required context")
        values = [elapsed(c["name"], c["app_id"]) for c in contexts]
        if all(value is not None for value in values):
            gate = max(values)

    rust_names = ("rust-quality", "rust-build-smoke", "rust-check")
    rust_sum = None
    if complete and all(len(by_name.get(name, [])) == 1 for name in rust_names):
        rust_sum = sum(duration for name, duration in durations if name in rust_names)
    return {
        "run_id": run["id"],
        "attempt": run["attempt"],
        "workflow_revision": run["workflow_revision"],
        "job_conclusions": counts,
        "complete_successful_job_set": complete,
        "server_required_gate_seconds": gate,
        "candidate_gate_seconds": elapsed("ci-required") if complete else None,
        "rust_runner_seconds": rust_sum,
        "workflow_runner_seconds": sum(value for _, value in durations) if complete else None,
        "execution_only_dag_seconds": None,
        "paid_cost": None,
        "adoption_decision": "not_evaluated",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence_json", type=Path)
    args = parser.parse_args()
    try:
        evidence = json.loads(args.evidence_json.read_text(encoding="utf-8"))
        print(json.dumps(summarize(evidence), indent=2, sort_keys=True))
    except (OSError, ValueError, TypeError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
