{ lib }:
let
  candidate = import ../scripts/ci/rust-source-candidate.nix;
  fixtureA = ./fixtures/source-filtering/a;
  fixtureB = ./fixtures/source-filtering/b;
  fixtureC = ./fixtures/source-filtering/c;
  fixtureD = ./fixtures/source-filtering/d;
  d = report fixtureD [ "docs/noise.md" ];
  report = root: reviewedExclusions: candidate { inherit lib root reviewedExclusions; };
  excluded = [ "docs/noise.md" ];
  a = report fixtureA excluded;
  b = report fixtureB excluded;
  c = report fixtureC excluded;
  rejected = root: paths: !(builtins.tryEval (toString (report root paths).candidate)).success;
in
# All fixtures are synthetic. Identity is a source-only observation.
assert toString a.unfiltered != toString b.unfiltered;
assert toString a.candidate == toString b.candidate;
assert toString a.candidate != toString c.candidate;
assert toString (report fixtureA [ ]).candidate == toString a.unfiltered;
assert rejected fixtureA [ "input.rs" ];
assert rejected fixtureA [ "docs/../input.rs" ];
assert rejected fixtureA [ "docs/missing.md" ];
assert rejected fixtureA [
  "docs/noise.md"
  "docs/noise.md"
];
assert rejected fixtureA [ "docs//noise.md" ];
assert rejected fixtureA [ 42 ];
assert rejected fixtureD [ "docs/leaf.md" ];
assert rejected fixtureD [ "docs/alias/keep.md" ];
assert (builtins.readDir (d.candidate + "/docs"))."leaf.md" == "symlink";
assert (builtins.readDir (d.candidate + "/docs")).alias == "symlink";
assert builtins.pathExists (d.candidate + "/docs/nested/keep.md");
# The probe is run in a Git checkout, not a source tarball.
assert builtins.pathExists (../. + "/.git");
assert rejected ../. [ ];
true
