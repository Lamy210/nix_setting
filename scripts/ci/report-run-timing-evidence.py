#!/usr/bin/env python3
"""Offline diagnostic for one normalized Actions run; never an adoption verdict."""

import argparse
from datetime import datetime
from collections import deque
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


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON key")
        result[key] = value
    return result


def execution_path(snapshot, run, intervals):
    """Compute longest weighted path from explicit, complete job-ID edges."""
    if snapshot is None:
        return None
    if not isinstance(snapshot, dict):
        raise ValueError("invalid DAG snapshot")
    if (not positive_int(snapshot.get("run_id"))
            or not positive_int(snapshot.get("run_attempt"))
            or snapshot["run_id"] != run["id"]
            or snapshot["run_attempt"] != run["attempt"]
            or snapshot.get("workflow_revision") != run["workflow_revision"]):
        raise ValueError("DAG identity mismatch")
    if snapshot.get("complete") is not True:
        return None
    entries = snapshot.get("jobs")
    if not isinstance(entries, list):
        raise ValueError("invalid DAG job list")
    predecessors = {}
    for entry in entries:
        if not isinstance(entry, dict) or not positive_int(entry.get("id")):
            raise ValueError("invalid DAG job identity")
        key = entry["id"]
        needs = entry.get("needs")
        if (key in predecessors or not isinstance(needs, list)
                or any(not positive_int(dep) for dep in needs)
                or len(set(needs)) != len(needs) or key in needs):
            raise ValueError("invalid or duplicate DAG dependency")
        predecessors[key] = needs
    if set(predecessors) != set(intervals):
        raise ValueError("DAG job coverage mismatch")
    successors = {key: [] for key in predecessors}
    indegree = {}
    for key, needs in predecessors.items():
        indegree[key] = len(needs)
        for dep in needs:
            if dep not in intervals:
                raise ValueError("unknown DAG dependency")
            if intervals[dep][1] > intervals[key][0]:
                raise ValueError("dependency timing contradiction")
            successors[dep].append(key)
    ready = deque(key for key, degree in indegree.items() if degree == 0)
    longest = {key: 0.0 for key in predecessors}
    visited = 0
    while ready:
        key = ready.popleft()
        start, end = intervals[key]
        longest[key] += (end - start).total_seconds()
        visited += 1
        for child in successors[key]:
            longest[child] = max(longest[child], longest[key])
            indegree[child] -= 1
            if indegree[child] == 0:
                ready.append(child)
    if visited != len(predecessors):
        raise ValueError("cyclic DAG")
    return max(longest.values(), default=0.0)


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
    intervals = {}
    counts = {}
    for job in jobs:
        if not isinstance(job, dict) or not positive_int(job.get("id")):
            raise ValueError("invalid job identity")
        if job["id"] in seen:
            raise ValueError("duplicate job identity")
        seen.add(job["id"])
        if (not positive_int(job.get("run_id")) or not positive_int(job.get("run_attempt"))
                or job["run_id"] != run["id"] or job["run_attempt"] != run["attempt"]):
            raise ValueError("mixed run or attempt")
        name = job.get("name")
        if not isinstance(name, str) or not name:
            raise ValueError("invalid job name")
        status = job.get("status")
        if status not in ("completed", "queued", "in_progress", "waiting", "pending", "requested"):
            raise ValueError("unknown job status")
        if status == "completed" and job.get("conclusion") in (None, "pending"):
            raise ValueError("missing completed job conclusion")
        conclusion = job.get("conclusion") if status == "completed" else "pending"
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
            intervals[job["id"]] = (start, end)

    def elapsed(name, app_id=None):
        matches = by_name.get(name, [])
        if len(matches) != 1:
            return None
        job = matches[0]
        if job.get("status") != "completed" or job.get("conclusion") != "success":
            return None
        if app_id is not None and (not positive_int(job.get("app_id")) or job["app_id"] != app_id):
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
    candidate_required = "unknown"
    if (complete and isinstance(required, dict)
            and positive_int(required.get("run_id"))
            and positive_int(required.get("run_attempt"))
            and required["run_id"] == run["id"]
            and required["run_attempt"] == run["attempt"]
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
            candidate_required = "required" if any(c["name"] == "ci-required" for c in contexts) else "not_required"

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
        "candidate_gate_seconds": elapsed("ci-required") if complete and candidate_required != "required" else None,
        "candidate_gate_required_status": candidate_required,
        "rust_runner_seconds": rust_sum,
        "workflow_runner_seconds": sum(value for _, value in durations) if complete else None,
        "execution_only_dag_seconds": execution_path(evidence.get("dag_snapshot"), run, intervals) if complete else None,
        "paid_cost": None,
        "adoption_decision": "not_evaluated",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence_json", type=Path)
    args = parser.parse_args()
    try:
        evidence = json.loads(args.evidence_json.read_text(encoding="utf-8"), object_pairs_hook=unique_object)
        print(json.dumps(summarize(evidence), indent=2, sort_keys=True))
    except (OSError, ValueError, TypeError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
