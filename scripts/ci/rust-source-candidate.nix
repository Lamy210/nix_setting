# Isolated source-only candidate. No production package, build or cache changes.
{
  lib,
  root,
  reviewedExclusions ? [ ],
}:
let
  fs = lib.fileset;
  # Only individually reviewed regular document files can be removed. Preserve
  # all unclassified input, including workflow and Desktop test dependencies.
  regularAt =
    parent: parts:
    let
      name = builtins.head parts;
      tail = builtins.tail parts;
      kind = (builtins.readDir parent).${name} or null;
      child = parent + "/${name}";
    in
    if tail == [ ] then
      if kind == "regular" then child else throw "excluded path is not a regular file"
    else if kind == "directory" then
      regularAt child tail
    else
      throw "excluded path has a missing or non-directory ancestor";
  exclusion =
    rel:
    if !builtins.isString rel then
      throw "excluded path must be a string"
    else
      let
        parts = lib.splitString "/" rel;
      in
      if
        builtins.match "(docs|openspec)/[A-Za-z0-9._/-]+[.]md" rel == null
        || builtins.any (part: part == "" || part == "." || part == "..") parts
      then
        throw "only exact reviewed Markdown paths under docs or openspec are allowed"
      else
        regularAt root parts;
  removed = map exclusion reviewedExclusions;
  valid =
    if !builtins.isPath root then
      throw "root must be a filesystem path from an isolated source export"
    else if builtins.pathExists (root + "/.git") then
      throw "use an isolated source export, not a Git working tree"
    else if builtins.length reviewedExclusions != builtins.length (lib.unique reviewedExclusions) then
      throw "duplicate excluded path"
    else
      builtins.deepSeq removed true;
in
assert valid;
{
  # This is a fileset baseline, not proof of the existing package's drvPath.
  unfiltered = fs.toSource {
    inherit root;
    fileset = root;
  };
  candidate = fs.toSource {
    inherit root;
    fileset = if removed == [ ] then root else fs.difference root (fs.unions removed);
  };
}
