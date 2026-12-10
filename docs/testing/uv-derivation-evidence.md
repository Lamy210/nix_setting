# uv derivation evidence (initial offline slice)

Refs #340 / #335. Collecting new Nix evidence, realization and runtime require an approved isolated environment. This script reads only already saved graph and lock files, never invokes Nix or modifies locks. Supply explicit shell drv identities from the root Python shell and independently copied Python template. Saved inputs should be private, because raw Nix JSON may contain environment values.

The parser recognizes the legacy derivation map and Nix 2.33+ v4 wrapper; see https://nix.dev/manual/nix/2.34/release-notes/rl-2.33 and https://nix.dev/manual/nix/2.34/protocols/json/derivation/. Unsupported versions and dynamic outputs are not accepted as successful evidence.

Run `python3 scripts/ci/report-uv-derivation-evidence.py --help` for arguments. Output contains only opaque SHA256 identities and fixed reason codes. Lock digest equality and candidate drv equality do not establish provenance, executable selection or cache reuse. Exit 3 = unknown (including all evaluation-only candidates), exit 2 = malformed/contract failure. No successful runtime exit is implemented in this slice. Use `python3 -m unittest discover -s tests -p 'test_uv_derivation_evidence.py'` for synthetic tests.

Remaining: pinned Nix collection, independent checkout validation, source/vendor classification, actual runtime path/version relation, full input and lock identity verification, approved cold/warm comparison and adoption review. No OpenSpec task is marked done. Rollback: revert this PR; no persistent cache, lock or service changes.
