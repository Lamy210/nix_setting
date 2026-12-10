# CI macOS timing baseline (diagnostic only)

Use this procedure for [Issue #252](https://github.com/Lamy210/nix_setting/issues/252). It reads **saved GitHub Actions job JSON** and makes no changes to workflows, caches, trusted inputs, or branch protection.

## Collect

From a workstation with `gh auth login` already configured, retrieve the full job list from each relevant `check` workflow run. Preserve run IDs, commit SHAs, OS/Xcode matrix version, workflow revision, run attempt, and cache context separately so comparisons can be matched.

```bash
gh api "repos/Lamy210/nix_setting/actions/runs/39801714239/jobs?per_page=100" > /tmp/jobs-39801714239.json
gh api "repos/Lamy210/nix_setting/actions/runs/39698132013/jobs?per_page=100" > /tmp/jobs-39698132013.json
python3 scripts/ci/report-workflow-timings.py /tmp/jobs-39801714239.json /tmp/jobs-39698132013.json
python3 -m unittest discover -s tests -p 'test_ci_timings.py'
```

If a workflow grows beyond one API page, save every page (`?per_page=100&page=N`) and pass every downloaded JSON file as an argument. The script deduplicates identical GitHub job IDs across files. If multiple captures of the same ID include both queued and completed snapshots, the completed snapshot takes precedence regardless of argument order. Two completed snapshots with conflicting job conclusion or timestamps are rejected rather than silently skewing measurements.

## Interpretation

- **Created → started:** the interval between GitHub job creation and job start. This includes scheduling, concurrency, and runner allocation. It is **not proof** of hosted-runner queueing alone.
- **Started → completed:** runner job execution elapsed time. It is not a billing figure.
- **Home Manager:** elapsed time of the named `build macos home-manager` step, reported only when that step succeeded.
- Reports group **macos-stable (macos-15)**, **macos-stable (macos-26)**, and **release-artifact-check** by exact job name. Changing the matrix Xcode path results in a separate group to prevent accidental comparison.
- p50 and p95 are nearest-rank percentiles, rounded to seconds. Only **completed successful** jobs contribute. Pending, cancelled, failed, skipped, and other conclusions have separate counters. Importing an identical job twice does not inflate the sample.
- Fewer than ten successful samples are exploratory. Include matched cold/warm-cache coverage, cancellation counts, the actual config and each run attempt. No cache hit/miss rates or cost can be inferred from job timestamps alone.
- Missing or impossible timestamps cause a nonzero exit code: never silently turn malformed API evidence into a reassuring zero-duration statistic.

## Optimization acceptance

The report **does not change** the required `openspec-check`, `flake-check`, `rust-check`, `lint`, `bootstrap-test`, `managed-nix-e2e`, or `release-artifact-check` contexts. Both macOS 15/26 build compatibility lanes, full Home Manager and nix-darwin system realization, and CLI/DMG mounted-app portability are required. Make cache or matrix optimizations in a separate, reviewed OpenSpec change with matched benchmark evidence and rollback criteria.

## Single-run evidence (experimental, #342)

`python3 scripts/ci/report-run-timing-evidence.py evidence.json` reads a **normalized, saved** evidence envelope; the legacy report above is unchanged. The caller must capture one workflow run and attempt, all expanded execution jobs (not reusable wrapper records), and the expected count from complete API pagination. The envelope contains `run` (id, attempt, workflow_revision, created_at, status, conclusion), `jobs_complete`, `expected_job_count`, and `jobs` (id, run_id, run_attempt, name, status, conclusion, started_at, completed_at, app_id). Match each job's app_id to its actual check run; do not invent it. An optional `required_snapshot` contains source, run_id, run_attempt and contexts (name, app_id). Capture protection settings at measurement time; when unavailable omit this snapshot. The script does not authenticate the supplied evidence.

The initial slice separates required gate, candidate gate, Rust job sum, and workflow job sum; incomplete or failed runs are not successful samples. Missing protection remains null even if the candidate gate is green. Duplicate job IDs and mixed attempts are rejected. Automatic DAG reconstruction, baseline pairing, formal guard evaluation, costs and authenticated evidence collection remain separate tasks. The output is diagnostic, not an adoption verdict. Stop using the new CLI to roll back; it has no workflow, cache, or protection effects.

### Optional execution-only DAG evidence

A `dag_snapshot` may contain `run_id`, `run_attempt`, `workflow_revision`, `complete` and `jobs` (each record has integer `id` and `needs`, a list of predecessor job IDs). Supply an independently reviewed expanded dependency graph, including matrix and reusable execution children, with exactly one record per execution job. Do not infer edges from finish times. Only a complete successful job set and a complete matching graph produce an execution-only longest path; absent/incomplete graph is null, invalid identities, edges, cycles or impossible dependency timing fail closed. This is a diagnostic, not elapsed gate time, paid cost or authenticated evidence. The candidate gate now also records required status (unknown/not_required/required); a confirmed required candidate is not reported as non-required. No existing CI gate changes.
