# Rust source filtering: isolated source identity probe

Refs #369, add-rust-package-source-filtering task 1.1/1.2 (partial).

The helper `scripts/ci/rust-source-candidate.nix` uses the pinned nixpkgs
`lib.fileset`. It starts with every file in a caller-supplied isolated source
export and removes only individually reviewed regular Markdown paths under
docs/ or openspec/. Unknown inputs are retained; traversal, missing paths,
duplicates and symlink ancestors/leaves are rejected. It refuses a root
containing .git. The caller must supply a clean export, not an arbitrary
untrusted filesystem tree, and verify exclusions are genuinely non-inputs.
No real repository document is approved for removal by this PR.

Run the synthetic source identity probe from the repository root:

```sh
nix eval --impure --json --expr '
  let f = builtins.getFlake (toString ./.);
  in import ./tests/source-filtering.nix { inherit (f.inputs.nixpkgs) lib; }
'
```

Expected: true. Existing lint job runs this small fixture probe without
installing an additional tool or adding a runner. Three synthetic source trees
distinguish unrelated document edits from required input edits. No package
build is triggered. All other existing lint steps are retained.
A fourth fixture checks symlink leaf/ancestor rejection and retention of
unexcluded symlinks and their target. The probe also rejects a non-string
exclusion and the actual Git checkout root. It must run from a Git checkout.

The source-only fileset baseline is not the production package source identity.
Empty directories are not represented by filesets. The helper does not prove
that an exclusion is safe, that the candidate can build, or that the CLI and
Desktop derivations match their test/sidecar identities. Real source inventory,
CLI and Desktop candidate derivation wiring, negative missing-fixture package
tests, native builds, approved measurements and adoption are separate tasks.
No production package, lock, cache, release or protection changes. Roll back by
reverting this probe and its lint step.
