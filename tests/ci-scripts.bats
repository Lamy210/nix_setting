#!/usr/bin/env bats

# A dependency bot must never bypass human review of workflow/installer changes.
@test "Renovate must not automatically merge dependency-update pull requests" {
  run python3 -c 'import json; from pathlib import Path; config=json.loads(Path("renovate.json").read_text(encoding="utf-8")); rules=config.get("packageRules", []); assert rules; assert config.get("automerge") is not True; assert all(rule.get("automerge") is not True for rule in rules)'
  [ "$status" -eq 0 ]
}



# Prevent accidental reintroduction of deprecated Node.js 20 actions and
# implicit Ubuntu OS migration into the always-on required CI path.
@test "required CI pins Node.js 24 Actions and explicit Ubuntu 24.04" {
  local workflow
  for workflow in \
    .github/workflows/check.yml \
    .github/workflows/ui-visual-regression.yml \
    .github/workflows/distribution-download-acceptance.yml \
    .github/workflows/linux-apply-e2e.yml; do
    [ -f "$workflow" ]
    run grep -nE 'ubuntu-latest|actions/checkout@11d5960a326750d5838078e36cf38b85af677262|actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02' "$workflow"
    [ "$status" -ne 0 ]
    grep -Fq 'actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1' "$workflow"
  done
  grep -Fq 'runs-on: ubuntu-24.04' .github/workflows/check.yml
  grep -Fq 'runs-on: ubuntu-24.04' .github/workflows/ui-visual-regression.yml
  grep -Fq 'actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9' .github/workflows/ui-visual-regression.yml
  grep -Fq 'actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9' .github/workflows/distribution-download-acceptance.yml
}

@test "Node.js 24 audit auto-discovers canary and rejects unapproved actions" {
  audit=scripts/ci/check-actions-runtime-policy.sh
  [ -f "$audit" ]
  grep -Fq 'workflows=(.github/workflows/*.yml .github/workflows/*.yaml)' "$audit"
  [ -f .github/workflows/extended-platform-compat-canary.yml ]
  grep -Fq 'actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1' .github/workflows/extended-platform-compat-canary.yml
  run bash "$audit"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS:"* ]]
}

@test "Linux release and E2E use identical flake-locked musl toolchain" {
  grep -Fq 'nix shell --inputs-from . nixpkgs#musl.dev --command ./scripts/ci/build-release-linux-cli.sh' .github/workflows/check.yml
  grep -Fq 'nix shell --inputs-from . nixpkgs#musl.dev --command ./scripts/ci/build-release-linux-cli.sh' .github/workflows/release.yml
  run grep -F 'apt-get install -y -qq musl-tools' .github/workflows/check.yml .github/workflows/release.yml
  [ "$status" -eq 1 ]
  [ -x scripts/ci/build-release-linux-cli.sh ]
}

@test "Linux release script rejects unavailable ELF inspection and dynamic interpreter" {
  fixture="$BATS_TEST_TMPDIR/musl-gate"
  script="$PWD/scripts/ci/build-release-linux-cli.sh"
  mkdir -p "$fixture/bin" "$fixture/target/x86_64-unknown-linux-musl/release"
  printf '#!/bin/bash\nexit 0\n' > "$fixture/target/x86_64-unknown-linux-musl/release/schneeforge"
  printf '#!/bin/bash\nexit 0\n' > "$fixture/bin/musl-gcc"
  cat > "$fixture/bin/cargo" <<'SH'
#!/bin/bash
[[ "$*" == "build --locked --release -p schneeforge --target x86_64-unknown-linux-musl" ]]
SH
  cat > "$fixture/bin/readelf" <<'SH'
#!/bin/bash
case "$MOCK_READELF" in
  fail) exit 9 ;;
  dynamic) printf '  INTERP\n' ;;
  static) printf '  LOAD\n' ;;
  *) exit 10 ;;
esac
SH
  chmod +x "$fixture/bin/"* "$fixture/target/x86_64-unknown-linux-musl/release/schneeforge"
  cd "$fixture"

  run env PATH="$fixture/bin:$PATH" MOCK_READELF=fail bash "$script"
  [ "$status" -ne 0 ]
  [[ "$output" == *"could not inspect release CLI program headers"* ]]
  [[ "$output" != *"built and verified"* ]]

  run env PATH="$fixture/bin:$PATH" MOCK_READELF=dynamic bash "$script"
  [ "$status" -ne 0 ]
  [[ "$output" == *"release CLI is not fully static"* ]]

  run env PATH="$fixture/bin:$PATH" MOCK_READELF=static bash "$script"
  [ "$status" -eq 0 ]
  [[ "$output" == *"built and verified"* ]]

  rm "$fixture/bin/musl-gcc"
  run env PATH="$fixture/bin" /bin/bash "$script"
  [ "$status" -ne 0 ]
  [[ "$output" == *"musl-gcc is required"* ]]
}

@test "Managed Nix E2E uses Nix Bats and avoids runner APT" {
  grep -Fq 'nix shell --inputs-from . nixpkgs#musl.dev --command ./scripts/ci/build-release-linux-cli.sh' .github/workflows/check.yml
  grep -Fq 'nix shell --inputs-from . nixpkgs#musl.dev --command ./scripts/ci/build-release-linux-cli.sh' .github/workflows/release.yml
  grep -Fq 'nix shell --inputs-from . nixpkgs#bats --command bats tests/managed-nix-e2e.bats' .github/workflows/check.yml
  grep -Fq 'musl-gcc is required for the static release build' scripts/ci/build-release-linux-cli.sh
  grep -Fq 'cargo build --locked --release -p schneeforge' scripts/ci/build-release-linux-cli.sh
  [ -x scripts/ci/build-release-linux-cli.sh ]
  grep -Fq "readelf -l \"\$BIN\"" scripts/ci/build-release-linux-cli.sh
  run grep -F 'apt-get' .github/workflows/check.yml
  [ "$status" -ne 0 ]
}

# scripts/ci/build-release-*.sh の gate logic を検証する。
# 実 binary build は CI job が担うため、ここでは grep pattern の
# 検出力 (false-negative / false-positive) を fixture で保証する。

# otool -L gate と同じ pattern。otool の dependency 行は行頭が
# indent されるため、^ 固定だと /nix/store 依存を見逃す (RC.2 follow-up)
NIX_STORE_PATTERN='^[[:space:]]*/nix/store/'

# build-release-macos-cli.sh の LC_RPATH 抽出 awk と同一の logic
extract_rpaths() {
  awk '
    $1 == "cmd" && $2 == "LC_RPATH" { in_rpath = 1; next }
    in_rpath && $1 == "path" { print $2; in_rpath = 0 }
  '
}

workflow_job_block() {
  local job="$1"
  awk -v header="  ${job}:" '
    $0 == header { in_job = 1; print; next }
    in_job && $0 ~ /^  [a-zA-Z0-9_-]+:$/ { exit }
    in_job { print }
  ' .github/workflows/check.yml
}

@test "otool gate pattern rejects indented /nix/store dependency" {
  output="$(printf 'result/bin/schneeforge:\n\t/nix/store/xxxx-libfoo.dylib (compatibility version)\n' \
    | grep -E "$NIX_STORE_PATTERN")"
  [ -n "$output" ]
}

@test "otool gate pattern rejects non-indented /nix/store dependency" {
  output="$(printf '/nix/store/xxxx-libfoo.dylib\n' | grep -E "$NIX_STORE_PATTERN")"
  [ -n "$output" ]
}

@test "otool gate pattern allows system libSystem dependency" {
  run sh -c "printf 'result/bin/schneeforge:\n\t/usr/lib/libSystem.B.dylib\n' | grep -E '$NIX_STORE_PATTERN'"
  [ "$status" -ne 0 ]
}

# LC_RPATH gate: @rpath 依存 + LC_RPATH /nix/store の組合せは
# otool -L には /nix/store が現れないため -l での抽出が必須
@test "LC_RPATH extraction rejects /nix/store rpath" {
  output="$(printf 'Load command 12\n      cmd LC_RPATH\n      cmdsize 32\n      path /nix/store/xxxx-libfoo/lib (offset 12)\n' \
    | extract_rpaths | grep '^/nix/store/')"
  [ -n "$output" ]
}

@test "LC_RPATH extraction allows /usr/local/lib rpath" {
  output="$(printf 'Load command 12\n      cmd LC_RPATH\n      cmdsize 32\n      path /usr/local/lib (offset 12)\n' \
    | extract_rpaths)"
  [ "$output" = "/usr/local/lib" ]
}

# readelf INTERP gate と同等の検査 (Linux static binary)
@test "INTERP gate pattern detects dynamic interpreter segment" {
  output="$(printf '  INTERP    0x0000000000000318\n' | grep -q INTERP && echo matched)"
  [ "$output" = "matched" ]
}

@test "INTERP gate pattern passes when no INTERP segment" {
  run sh -c "printf '  LOAD    0x0000000000000000\n' | grep -q INTERP"
  [ "$status" -ne 0 ]
}

# --- check-macos-portability.sh の arm64 判定 (RC.4 DMG 事故で追加) ---

@test "arm64 gate accepts arm64 architecture string" {
  output="$(printf 'arm64\n' | grep -qE '^(arm64|\*arm64)' && echo matched)"
  [ "$output" = "matched" ]
}

@test "arm64 gate rejects x86_64 architecture string" {
  run sh -c "printf 'x86_64\n' | grep -qE '^(arm64|\*arm64)'"
  [ "$status" -ne 0 ]
}

# --- build-release-macos-dmg.sh の pin 検証 ---

@test "tauri CLI sha256 pin is exact length" {
  SHA="$(grep '^TAURI_CLI_SHA256=' scripts/ci/build-release-macos-dmg.sh | cut -d'"' -f2)"
  [ "${#SHA}" -eq 64 ]
}

@test "tauri CLI download URL embeds pinned version" {
  VERSION="$(grep '^TAURI_CLI_VERSION=' scripts/ci/build-release-macos-dmg.sh | cut -d'"' -f2)"
  URL="$(grep '^TAURI_CLI_URL=' scripts/ci/build-release-macos-dmg.sh | sed "s/\${TAURI_CLI_VERSION}/$VERSION/" | cut -d'"' -f2)"
  echo "$URL" | grep -q "tauri-cli-v${VERSION}/"
}

@test "dmg script gates mounted app binary not raw build output" {
  grep -q 'hdiutil attach' scripts/ci/build-release-macos-dmg.sh
  grep -q 'check-macos-portability.sh' scripts/ci/build-release-macos-dmg.sh
  grep -q 'CFBundleShortVersionString' scripts/ci/build-release-macos-dmg.sh
}

# --- DMG 内 CLI sidecar (GUI escalation 先) の gate ---

@test "dmg script builds CLI before tauri bundle (externalBin source)" {
  # build script は target/<profile>/schneeforge を stage 元にするため、
  # tauri build の前に CLI build が必要
  CLI_BUILD_LINE="$(grep -n 'cargo build --release -p schneeforge' scripts/ci/build-release-macos-dmg.sh | cut -d: -f1)"
  TAURI_BUILD_LINE="$(grep -n 'TAURI_BIN. build' scripts/ci/build-release-macos-dmg.sh | cut -d: -f1 | head -1)"
  [ -n "$CLI_BUILD_LINE" ]
  [ -n "$TAURI_BUILD_LINE" ]
  [ "$CLI_BUILD_LINE" -lt "$TAURI_BUILD_LINE" ]
}

@test "dmg script verifies CLI sidecar inside mounted app" {
  # tauri 2.x は bundle 時に triple suffix を除去する
  grep -q 'MacOS/schneeforge-cli' scripts/ci/build-release-macos-dmg.sh
}

# scripts/ci/slsa_predicate.py の出力構造検証 (add-release-attestation-bundles)。
# cosign 署名は OIDC 依存で PR CI では実行できないため、純粋 logic である
# predicate 生成のみ dummy 値で検証する (D6)
DUMMY_SHA="0123456789abcdef0123456789abcdef01234567"

@test "slsa predicate contains builder id, materials sha1 and entrypoint" {
  tmp="$(mktemp -d)"
  python3 scripts/ci/slsa_predicate.py v9.9.9-rc.9 "$DUMMY_SHA" "refs/tags/v9.9.9-rc.9" "$tmp/predicate.json"
  python3 - "$tmp/predicate.json" "$DUMMY_SHA" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    p = json.load(f)
assert p["builder"]["id"] == "https://github.com/Lamy210/nix_setting/.github/workflows/release.yml@refs/tags/v9.9.9-rc.9", p["builder"]
assert p["materials"][0]["digest"]["sha1"] == sys.argv[2], p["materials"]
assert p["invocation"]["configSource"]["entryPoint"] == ".github/workflows/release.yml"
assert p["invocation"]["configSource"]["digest"]["sha1"] == sys.argv[2]
PY
}

@test "slsa predicate rejects malformed source sha" {
  tmp="$(mktemp -d)"
  run python3 scripts/ci/slsa_predicate.py v9.9.9 "not-a-sha" "refs/tags/v9.9.9" "$tmp/predicate.json"
  [ "$status" -ne 0 ]
}

@test "critical Cargo build/test/check/clippy gates must reject lockfile mutation" {
  workflow=.github/workflows/check.yml
  # Only executable Cargo invocations are scanned: comments and step labels are excluded.
  pattern='^[[:space:]]*(run:[[:space:]]*)?(nix develop( \.[^[:space:]]+)? --command[[:space:]]+)?cargo (test|check|build|clippy)([[:space:]]|$)'
  matching_count="$(grep -Ec "$pattern" "$workflow")"
  [ "$matching_count" -ge 11 ]
  run bash -c 'grep -E "$1" "$2" | grep -v -- "--locked"' _ "$pattern" "$workflow"
  [ "$status" -eq 1 ]
}

@test "root and desktop lockfiles are both checked without dependency resolution" {
  [ -s Cargo.lock ]
  [ -s apps/desktop/src-tauri/Cargo.lock ]
  grep -qF 'cargo test --locked' .github/workflows/check.yml
  build_block="$(workflow_job_block rust-build-smoke)"
  echo "$build_block" | grep -Fq 'cargo check --locked --release --offline --manifest-path apps/desktop/src-tauri/Cargo.toml'
}

@test "unlocked Cargo command inside named Nix devShell is rejected" {
  tmp="$(mktemp)"
  printf 'run: nix develop .#schneeforge-desktop --command cargo check --release\n' > "$tmp"
  pattern='^[[:space:]]*(run:[[:space:]]*)?(nix develop( \.[^[:space:]]+)? --command[[:space:]]+)?cargo (test|check|build|clippy)([[:space:]]|$)'
  run bash -c 'grep -E "$1" "$2" | grep -v -- "--locked"' _ "$pattern" "$tmp"
  rm -f -- "$tmp"
  [ "$status" -eq 0 ]
  [[ "$output" == *"cargo check --release"* ]]
}

@test "unlocked Cargo invocation is detected by the CI contract rule" {
  tmp="$(mktemp)"
  printf 'run: cargo test --locked\nrun: cargo build --release -p schneeforge\n' > "$tmp"
  pattern='^[[:space:]]*(run:[[:space:]]*)?(nix develop( \.[^[:space:]]+)? --command[[:space:]]+)?cargo (test|check|build|clippy)([[:space:]]|$)'
  run bash -c 'grep -E "$1" "$2" | grep -v -- "--locked"' _ "$pattern" "$tmp"
  rm -f "$tmp"
  [ "$status" -eq 0 ]
  [[ "$output" == *'cargo build --release -p schneeforge'* ]]
}

# --- check.yml critical-path contract (refactor-ci-critical-path) ---

@test "rust required check fans out to two workers and aggregates fail-closed" {
  workflow=.github/workflows/check.yml
  grep -q '^  rust-quality:$' "$workflow"
  grep -q '^  rust-build-smoke:$' "$workflow"
  run grep -q '^  rust-cli-smoke:$' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q '^  rust-desktop-smoke:$' "$workflow"
  [ "$status" -ne 0 ]
  grep -q '^  rust-check:$' "$workflow"

  rust_check_block="$(workflow_job_block rust-check)"
  echo "$rust_check_block" | grep -q 'needs: \[rust-quality, rust-build-smoke\]'
  echo "$rust_check_block" | grep -q 'if:.*!cancelled()'
  echo "$rust_check_block" | grep -q 'needs.rust-quality.result'
  echo "$rust_check_block" | grep -q 'needs.rust-build-smoke.result'
}

@test "build smoke uses locked Nix desktop dependencies and checks compilation" {
  build_block="$(workflow_job_block rust-build-smoke)"
  quality_block="$(workflow_job_block rust-quality)"
  echo "$build_block" | grep -Fq 'nix develop .#schneeforge-desktop --command cargo check --locked --release'
  echo "$build_block" | grep -Fq 'cargo build --locked --release -p schneeforge'
  grep -Fq 'webkitgtk_4_1' modules/flake-parts/packages.nix
  grep -Fq 'libayatana-appindicator' modules/flake-parts/packages.nix
  grep -Fq 'cargoRoot = "apps/desktop/src-tauri"' modules/flake-parts/packages.nix
  grep -Fq 'buildAndTestSubdir = "apps/desktop/src-tauri"' modules/flake-parts/packages.nix
  grep -Fq 'lockFile = ../../apps/desktop/src-tauri/Cargo.lock' modules/flake-parts/packages.nix
  grep -Fq '"fix-path-env-0.0.0" = "sha256-' modules/flake-parts/packages.nix
  echo "$build_block" | grep -Fq "cmp \"\$vendor/Cargo.lock\" apps/desktop/src-tauri/Cargo.lock"
  echo "$build_block" | grep -Fq 'cargo check --locked --release --offline'
  echo "$build_block" | grep -Fq "CARGO_HOME=\"\$(mktemp -d)\""
  echo "$build_block" | grep -Fq -- "--config \"\$vendor/.cargo/config.toml\""
  echo "$build_block" | grep -Fq 'source.vendored-sources.directory='
  echo "$build_block" | grep -Fq 'realize Desktop package and verify bundled CLI'
  echo "$build_block" | grep -Fq "cmp \"\$desktop/bin/schneeforge-cli\" \"\$cli/bin/schneeforge\""
  run grep -q 'cargo build --manifest-path apps/desktop/src-tauri/Cargo.toml' <<<"$build_block"
  [ "$status" -ne 0 ]
  run grep -q 'cargo check --manifest-path apps/desktop/src-tauri/Cargo.toml' <<<"$quality_block"
  [ "$status" -ne 0 ]
}

@test "flake gate evaluates developer profile and realizes minimal profile" {
  flake_block="$(workflow_job_block flake-check)"
  echo "$flake_block" | grep -q 'nix flake check --allow-import-from-derivation'
  echo "$flake_block" | grep -q 'nix eval .#homeConfigurations.linux.activationPackage.drvPath'
  echo "$flake_block" | grep -q 'nix eval .#homeConfigurations.linux-arm.activationPackage.drvPath'
  echo "$flake_block" | grep -Fq "nix build .#homeConfigurations.linux.activationPackage --override-input profile \"path:\$PWD/tests/fixtures/profile-minimal.nix\""
  grep -q 'profile = "minimal"' tests/fixtures/profile-minimal.nix
  run grep -Eq 'run: nix build \.#homeConfigurations\.linux\.activationPackage$' <<<"$flake_block"
  [ "$status" -ne 0 ]
}

@test "ci-required aggregates required, macOS, and acceptance checks fail-closed" {
  ci_required_block="$(workflow_job_block ci-required)"
  [ -n "$ci_required_block" ]
  echo "$ci_required_block" | grep -Fq "if: \${{ !cancelled() }}"
  for job in macos-check openspec-check flake-check rust-check lint bootstrap-test managed-nix-e2e release-artifact-check ui-visual-acceptance distribution-download-acceptance linux-real-apply-acceptance; do
    echo "$ci_required_block" | grep -Fq "needs.$job.result"
  done
  echo "$ci_required_block" | grep -Fq "MACOS_CHECK: \${{ needs.macos-check.result }}"
  echo "$ci_required_block" | grep -Fq "\"\$MACOS_CHECK\""
  echo "$ci_required_block" | grep -Fq "if [ \"\$result\" != \"success\" ]; then"
}

# --- macOS compatibility matrix contract (add-macos-compatibility-matrix) ---

@test "stable macOS matrix pins supported runner and Xcode pairs" {
  workflow=.github/workflows/check.yml
  grep -q '^  macos-stable:$' "$workflow"
  block="$(workflow_job_block macos-stable)"
  echo "$block" | grep -q 'fail-fast: false'
  echo "$block" | grep -q 'os: macos-15'
  echo "$block" | grep -q 'xcode: /Applications/Xcode_26.3.app/Contents/Developer'
  echo "$block" | grep -q 'os: macos-26'
  echo "$block" | grep -q 'xcode: /Applications/Xcode_26.6.app/Contents/Developer'
  echo "$block" | grep -Fq "DEVELOPER_DIR: \${{ matrix.xcode }}"
}

@test "macos-check remains fail-closed and is required by ci-required" {
  macos_check="$(workflow_job_block macos-check)"
  echo "$macos_check" | grep -q 'needs: \[macos-stable\]'
  echo "$macos_check" | grep -Fq "if: \${{ !cancelled() }}"
  echo "$macos_check" | grep -Fq 'needs.macos-stable.result'
  echo "$macos_check" | grep -Fq "if [ \"\$MACOS_STABLE\" != \"success\" ]; then"
  ci_required="$(workflow_job_block ci-required)"
  echo "$ci_required" | grep -Fq 'needs.macos-check.result'
  rust_check="$(workflow_job_block rust-check)"
  echo "$rust_check" | grep -Fq "if: \${{ !cancelled() }}"
  echo "$rust_check" | grep -Fq "if [ \"\$result\" != \"success\" ]; then"
}

@test "shipping macOS paths pin macos-26 and Xcode 26.6" {
  release=.github/workflows/release.yml
  release_artifact="$(workflow_job_block release-artifact-check)"
  echo "$release_artifact" | grep -q 'runs-on: macos-26'
  echo "$release_artifact" | grep -q 'DEVELOPER_DIR: /Applications/Xcode_26.6.app/Contents/Developer'
  grep -q 'os: macos-26' "$release"
  grep -q '/Applications/Xcode_26.6.app/Contents/Developer' "$release"
}

@test "active macOS build paths do not use macos-latest" {
  run grep -nE 'runs-on: macos-latest|os: macos-latest' .github/workflows/check.yml .github/workflows/release.yml
  [ "$status" -ne 0 ]
}

@test "xcode 27 canary is isolated from pull requests and required gates" {
  workflow=.github/workflows/macos-preview-canary.yml
  [ -f "$workflow" ]
  grep -q 'xcode-27' "$workflow"
  run grep -q 'pull_request:' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q 'continue-on-error: true' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q 'xcode-27' .github/workflows/check.yml .github/workflows/release.yml
  [ "$status" -ne 0 ]
}

# --- Windows portability contract (add-windows-wsl2-platform) ---

@test "windows-check is pinned, hermetic and non-required" {
  workflow=.github/workflows/check.yml
  grep -q '^  windows-check:$' "$workflow"

  windows_check="$(workflow_job_block windows-check)"
  echo "$windows_check" | grep -q 'runs-on: windows-2025'
  echo "$windows_check" | grep -q 'cargo check --locked --workspace'
  echo "$windows_check" | grep -q 'cargo test --locked -p schneeforge-core'
  echo "$windows_check" | grep -q 'cargo test --locked -p schneeforge --bin schneeforge'
  echo "$windows_check" | grep -q 'cargo test --locked -p schneeforge --test windows_cli_contract'
  echo "$windows_check" | grep -q 'schneeforge.exe --version'
  echo "$windows_check" | grep -q 'schneeforge.exe --help'

  ci_required="$(workflow_job_block ci-required)"
  run grep -q 'windows-check' <<<"$ci_required"
  [ "$status" -ne 0 ]

  release_artifact="$(workflow_job_block release-artifact-check)"
  run grep -q 'windows-check' <<<"$release_artifact"
  [ "$status" -ne 0 ]
  run grep -q 'windows-check' .github/workflows/release.yml
  [ "$status" -ne 0 ]
}

@test "real WSL canary is isolated and exercises launcher transport" {
  workflow=.github/workflows/windows-wsl-canary.yml
  [ -f "$workflow" ]
  grep -q 'runs-on: windows-2025' "$workflow"
  grep -q 'schedule:' "$workflow"
  grep -q 'workflow_dispatch:' "$workflow"
  grep -q 'branches: \[develop\]' "$workflow"
  run grep -q 'pull_request:' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q 'continue-on-error: true' "$workflow"
  [ "$status" -ne 0 ]
  grep -q 'wsl --install Ubuntu --no-launch --web-download' "$workflow"
  grep -q 'wsl --list --verbose' "$workflow"
  grep -q 'cargo build -p schneeforge' "$workflow"
  grep -Fq 'wsl -d Ubuntu --exec schneeforge __backend-info' "$workflow"
  [ "$(grep -Fc '[System.Diagnostics.ProcessStartInfo]::new()' "$workflow")" -eq 2 ]
  grep -Fq "\$startInfo.ArgumentList.Add('--wsl-distro')" "$workflow"
  grep -Fq "\$startInfo.ArgumentList.Add('Ubuntu')" "$workflow"
  grep -Fq "\$startInfo.ArgumentList.Add('canary-transport')" "$workflow"
  grep -Fq "\$startInfo.ArgumentList.Add('a b;\$(x)')" "$workflow"
  grep -Fq "\$startInfo.RedirectStandardOutput = \$true" "$workflow"
  grep -Fq "\$startInfo.RedirectStandardError = \$true" "$workflow"
  grep -Fq "\$startInfo.Environment['SCHNEEFORGE_WSL_DISTRO'] = 'Ubuntu'" "$workflow"
  grep -Fq "a b;\$(x)" "$workflow"
  grep -q '23' "$workflow"
  run grep -Fq 'Equivalent CLI selector contract: --wsl-distro Ubuntu' "$workflow"
  [ "$status" -ne 0 ]
  run grep -Fq '& .\target\debug\schneeforge.exe' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q 'windows-wsl-canary' .github/workflows/check.yml .github/workflows/release.yml
  [ "$status" -ne 0 ]
}


# --- macOS Managed Nix lifecycle acceptance contract ---

@test "macOS Managed Nix lifecycle acceptance is manual isolated and release-pinned" {
  workflow=.github/workflows/macos-managed-nix-lifecycle.yml
  script=scripts/ci/macos-managed-nix-lifecycle.sh

  [ -f "$workflow" ]
  [ -f "$script" ]

  grep -q '^  workflow_dispatch:' "$workflow"
  grep -q 'runs-on: macos-15' "$workflow"
  grep -q 'run: bash scripts/ci/macos-managed-nix-lifecycle.sh' "$workflow"
  grep -q 'ACCEPTANCE_LOG_DIR' "$workflow"

  run grep -q 'pull_request:' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q '^  push:' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q '^  schedule:' "$workflow"
  [ "$status" -ne 0 ]
  run grep -q 'install-nix-action' "$workflow"
  [ "$status" -ne 0 ]

  grep -q 'GITHUB_ACTIONS' "$script"
  grep -q 'uname -m' "$script"
  grep -q 'cd "[$]WORK_DIR"' "$script"
  grep -q 'unset NIX_SETTING_DIR' "$script"
  grep -q 'sanitize_logs' "$script"
  grep -q 'CHECKSUMS.txt' "$script"
  grep -q 'shasum -a 256' "$script"
  grep -q 'nix install --yes' "$script"
  grep -q 'ExistingNixDetected' "$script"
  grep -q 'nix doctor' "$script"
  grep -q 'nix uninstall' "$script"
  grep -q 'reinstall' "$script"

  # Flakes capability smoke must be deterministic and must not consume the
  # unauthenticated GitHub API rate limit used by github: flake refs.
  grep -q 'local-flake-smoke' "$script"
  grep -q 'flake metadata "path:' "$script"
  run grep -q 'flake metadata "github:' "$script"
  [ "$status" -ne 0 ]

  # macOS may retain a bare synthetic /nix path after a successful uninstall.
  # Judge cleanup by runtime/state remnants instead of path existence alone.
  grep -q 'verify_uninstall_state' "$script"
  grep -q 'nix-mounted=' "$script"
  grep -q 'receipt-exists=' "$script"
  grep -q 'store-exists=' "$script"
  grep -q "\^_nixbld" "$script"
  grep -q 'org.nixos.nix-daemon' "$script"

  grep -q 'scripts/ci/macos-managed-nix-lifecycle.sh' .github/workflows/check.yml
  run grep -q 'macos-managed-nix-lifecycle.yml' .github/workflows/check.yml .github/workflows/release.yml
  [ "$status" -ne 0 ]
}


# --- Managed Nix bump macOS acceptance contract ---

@test "Managed Nix bump gets fresh-host macOS branch lifecycle acceptance" {
  workflow=.github/workflows/managed-nix-bump-acceptance.yml
  script=scripts/ci/macos-managed-nix-lifecycle.sh

  [ -f "$workflow" ]
  grep -q '^  pull_request:' "$workflow"
  grep -q 'bootstrap-manifest.toml' "$workflow"
  grep -q 'runs-on: macos-15' "$workflow"
  grep -q 'build-release-macos-cli.sh' "$workflow"
  grep -q -- '--local-binary' "$workflow"
  grep -q 'test ! -e /nix' "$workflow"
  grep -q '! command -v nix' "$workflow"
  grep -q 'ACCEPTANCE_LOG_DIR' "$workflow"

  # Acceptance must begin Nix-less; installing Nix before the lifecycle test
  # would invalidate the fresh-host contract.
  run grep -q 'install-nix-action' "$workflow"
  [ "$status" -ne 0 ]

  # The shared helper keeps release-tag verification and gains a local binary
  # mode for pre-release branch validation.
  grep -q 'MODE="release"' "$script"
  grep -q -- '--local-binary' "$script"
  grep -q 'using locally built branch CLI' "$script"
  grep -q 'release CLI SHA256 mismatch' "$script"
  grep -q 'Managed Nix branch lifecycle acceptance helper passed' "$script"
}


# --- Managed Nix bump manifest contract ---

@test "bootstrap manifest updater preserves comments and fails closed on schema drift" {
  script=scripts/ci/update-bootstrap-manifest.py
  [ -f "$script" ]

  tmp="$(mktemp -d)"
  manifest="$tmp/bootstrap-manifest.toml"
  cat >"$manifest" <<'EOF'
# retained header
# retained explanation

[managed_nix]
version = "2.35.1"

[managed_nix.sha256_by_arch]
x86_64-linux = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
aarch64-linux = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
aarch64-darwin = "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
EOF

  python3 "$script" "$manifest" \
    --version 2.35.2 \
    --x86-64-linux 5448a1cd70ad945cb4d36365defbaf3731eba38e23859f3dc8bd7418e1946acc \
    --aarch64-linux a1b35e56da5adadbc117c3cf17b83948ac657f3c0bd79d47bbe0aa70832b5c8e \
    --aarch64-darwin 6314b195321b3acc6826b1c5d66bb9cf9306c8231c6dbb745f51a04c3bcee235

  grep -q '^# retained header$' "$manifest"
  grep -q '^# retained explanation$' "$manifest"
  grep -q '^version = "2.35.2"$' "$manifest"
  grep -q '^x86_64-linux = "5448a1cd70ad945cb4d36365defbaf3731eba38e23859f3dc8bd7418e1946acc"$' "$manifest"
  grep -q '^aarch64-linux = "a1b35e56da5adadbc117c3cf17b83948ac657f3c0bd79d47bbe0aa70832b5c8e"$' "$manifest"
  grep -q '^aarch64-darwin = "6314b195321b3acc6826b1c5d66bb9cf9306c8231c6dbb745f51a04c3bcee235"$' "$manifest"

  cp "$manifest" "$tmp/duplicate.toml"
  printf '%s\n' 'version = "9.9.9"' >>"$tmp/duplicate.toml"
  run python3 "$script" "$tmp/duplicate.toml" \
    --version 2.35.2 \
    --x86-64-linux 5448a1cd70ad945cb4d36365defbaf3731eba38e23859f3dc8bd7418e1946acc \
    --aarch64-linux a1b35e56da5adadbc117c3cf17b83948ac657f3c0bd79d47bbe0aa70832b5c8e \
    --aarch64-darwin 6314b195321b3acc6826b1c5d66bb9cf9306c8231c6dbb745f51a04c3bcee235
  [ "$status" -ne 0 ]
  echo "$output" | grep -q 'expected exactly one manifest field'

  grep -v '^aarch64-linux = ' "$manifest" >"$tmp/missing.toml"
  run python3 "$script" "$tmp/missing.toml" \
    --version 2.35.2 \
    --x86-64-linux 5448a1cd70ad945cb4d36365defbaf3731eba38e23859f3dc8bd7418e1946acc \
    --aarch64-linux a1b35e56da5adadbc117c3cf17b83948ac657f3c0bd79d47bbe0aa70832b5c8e \
    --aarch64-darwin 6314b195321b3acc6826b1c5d66bb9cf9306c8231c6dbb745f51a04c3bcee235
  [ "$status" -ne 0 ]
  echo "$output" | grep -q 'expected exactly one manifest field'
}


@test "nix-installer bump inputs are normalized and fail closed before manifest mutation" {
  normalize=scripts/ci/normalize-nix-installer-version.py
  update=scripts/ci/update-bootstrap-manifest.py
  [ -f "$normalize" ]
  [ -f "$update" ]

  run python3 "$normalize" v2.35.2
  [ "$status" -eq 0 ]
  [ "$output" = "2.35.2" ]

  run python3 "$normalize" 2.35.2
  [ "$status" -eq 0 ]
  [ "$output" = "2.35.2" ]

  run python3 "$normalize" 184467440737095516160.0.0
  [ "$status" -eq 0 ]
  [ "$output" = "184467440737095516160.0.0" ]

  for invalid in \
    v02.35.2 \
    2.35.2-rc.1 \
    2.35.2+build.1 \
    '2.٣٥.2' \
    '2.35.2;echo-pwned' \
    ''; do
    run python3 "$normalize" "$invalid"
    [ "$status" -ne 0 ]
  done

  tmp="$(mktemp -d)"
  manifest="$tmp/bootstrap-manifest.toml"
  cat >"$manifest" <<'EOF'
# retained header

[managed_nix]
version = "2.35.1"

[managed_nix.sha256_by_arch]
x86_64-linux = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
aarch64-linux = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
aarch64-darwin = "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
EOF

  run python3 "$update" "$manifest" \
    --version 2.35.2 \
    --x86-64-linux AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA \
    --aarch64-linux BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB \
    --aarch64-darwin CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
  [ "$status" -eq 0 ]
  grep -q '^x86_64-linux = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"$' "$manifest"

  before="$(sha256sum "$manifest" | awk '{print $1}')"
  run python3 "$update" "$manifest" \
    --version 2.35.2+build.1 \
    --x86-64-linux aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa \
    --aarch64-linux bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb \
    --aarch64-darwin cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
  [ "$status" -ne 0 ]
  [ "$(sha256sum "$manifest" | awk '{print $1}')" = "$before" ]

  run python3 "$update" "$manifest" \
    --version 2.35.2-rc.1 \
    --x86-64-linux aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa \
    --aarch64-linux bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb \
    --aarch64-darwin cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
  [ "$status" -ne 0 ]
  [ "$(sha256sum "$manifest" | awk '{print $1}')" = "$before" ]

  run python3 "$update" "$manifest" \
    --version 2.35.2 \
    --x86-64-linux not-a-sha256 \
    --aarch64-linux bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb \
    --aarch64-darwin cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
  [ "$status" -ne 0 ]
  [ "$(sha256sum "$manifest" | awk '{print $1}')" = "$before" ]
}


# --- GUI self-update Step 2 manifest generator contract ---

@test "updater manifest generator emits darwin-aarch64 static JSON" {
  script=scripts/ci/generate-updater-manifest.py
  [ -f "$script" ]

  tmp="$(mktemp -d)"
  printf '%s\n' 'trusted-signature-content' >"$tmp/update.sig"

  python3 "$script" \
    --tag v0.3.0 \
    --artifact SchneeForge.app.tar.gz \
    --signature-file "$tmp/update.sig" \
    --output "$tmp/latest.json"

  python3 - "$tmp/latest.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    doc = json.load(f)
assert doc["version"] == "0.3.0", doc
assert set(doc["platforms"]) == {"darwin-aarch64"}, doc
entry = doc["platforms"]["darwin-aarch64"]
assert entry["url"] == "https://github.com/Lamy210/nix_setting/releases/download/v0.3.0/SchneeForge.app.tar.gz", entry
assert entry["signature"] == "trusted-signature-content", entry
PY
}

@test "updater manifest generator is deterministic and fails closed on invalid inputs" {
  script=scripts/ci/generate-updater-manifest.py
  tmp="$(mktemp -d)"
  printf '%s\n' 'trusted-signature-content' >"$tmp/update.sig"

  python3 "$script" --tag v0.3.0 --artifact SchneeForge.app.tar.gz --signature-file "$tmp/update.sig" --output "$tmp/one.json"
  python3 "$script" --tag v0.3.0 --artifact SchneeForge.app.tar.gz --signature-file "$tmp/update.sig" --output "$tmp/two.json"
  cmp "$tmp/one.json" "$tmp/two.json"

  for invalid_tag in \
    not-semver \
    v01.2.3 \
    v1.02.3 \
    v1.2.03 \
    v1.2.3-01 \
    v1.2.3-alpha..1 \
    'v1٢.2.3' \
    v1.2.3-; do
    run python3 "$script" --tag "$invalid_tag" --artifact SchneeForge.app.tar.gz --signature-file "$tmp/update.sig" --output "$tmp/latest.json"
    [ "$status" -ne 0 ]
    [ ! -e "$tmp/latest.json" ]
  done

  python3 "$script" --tag v1.2.3-rc.1+build.5 --artifact SchneeForge.app.tar.gz --signature-file "$tmp/update.sig" --output "$tmp/latest.json"
  python3 - "$tmp/latest.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    doc = json.load(f)
assert doc["version"] == "1.2.3-rc.1+build.5", doc
assert "/v1.2.3-rc.1%2Bbuild.5/" in doc["platforms"]["darwin-aarch64"]["url"], doc
PY

  : >"$tmp/empty.sig"
  run python3 "$script" --tag v0.3.0 --artifact SchneeForge.app.tar.gz --signature-file "$tmp/empty.sig" --output "$tmp/latest.json"
  [ "$status" -ne 0 ]
  [ ! -e "$tmp/latest.json" ]

  run python3 "$script" --tag v0.3.0 --artifact 'https://evil.example/update.tar.gz' --signature-file "$tmp/update.sig" --output "$tmp/latest.json"
  [ "$status" -ne 0 ]
  [ ! -e "$tmp/latest.json" ]
}


# --- Release metadata SemVer contract ---

@test "release metadata scripts share fail-closed SemVer validation" {
  tmp="$(mktemp -d)"
  revision=0123456789abcdef0123456789abcdef01234567

  ./scripts/ci/generate-release-metadata.sh \
    v9.9.9-rc.1+build.5 "$revision" "$tmp/valid.json"
  python3 - "$tmp/valid.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    doc = json.load(f)
assert doc["version"] == "9.9.9-rc.1+build.5", doc
assert doc["channel"] == "preview", doc
assert doc["minimum_schneeforge_version"] == doc["version"], doc
PY

  for invalid_tag in \
    9.9.9 \
    v09.9.9 \
    v9.09.9 \
    v9.9.09 \
    v9.9.9-01 \
    v9.9.9-alpha..1 \
    'v9٩.9.9' \
    v9.9.9-; do
    rm -f "$tmp/invalid.json"
    run ./scripts/ci/generate-release-metadata.sh \
      "$invalid_tag" "$revision" "$tmp/invalid.json"
    [ "$status" -ne 0 ]
    [ ! -e "$tmp/invalid.json" ]
  done

  cp "$tmp/valid.json" "$tmp/tampered.json"
  python3 - "$tmp/tampered.json" <<'PY'
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    doc = json.load(f)
doc["version"] = "09.9.9"
with open(path, "w", encoding="utf-8") as f:
    json.dump(doc, f)
    f.write("\n")
PY
  run python3 scripts/ci/verify_release_metadata.py \
    v9.9.9-rc.1+build.5 "$tmp/tampered.json"
  [ "$status" -ne 0 ]
  echo "$output" | grep -q "invalid SemVer version"
}

# --- GUI self-update Step 2 release activation contract ---

@test "GUI updater release preparation is activation-gated and fail-closed" {
  release=.github/workflows/release.yml
  dmg=scripts/ci/build-release-macos-dmg.sh
  generator=scripts/ci/generate-updater-manifest.py

  [ -f "$generator" ]

  grep -q 'SCHNEEFORGE_UPDATER_ACTIVATED' "$release"
  grep -q 'SCHNEEFORGE_UPDATER_PUBKEY' "$release"
  grep -q 'TAURI_SIGNING_PRIVATE_KEY' "$release"
  # Production private key must be scoped to the Tauri build step rather than
  # the whole build-dmg job (checkout/cache/diagnostics must not receive it).
  grep -qE '^          TAURI_SIGNING_PRIVATE_KEY:' "$release"
  grep -qE '^          TAURI_SIGNING_PRIVATE_KEY_PASSWORD:' "$release"
  run grep -qE '^      TAURI_SIGNING_PRIVATE_KEY:' "$release"
  [ "$status" -ne 0 ]
  run grep -qE '^      TAURI_SIGNING_PRIVATE_KEY_PASSWORD:' "$release"
  [ "$status" -ne 0 ]
  grep -q 'generate-updater-manifest.py' "$release"
  grep -q 'schneeforge-updater' "$release"
  grep -q 'latest.json' "$release"

  grep -q 'SCHNEEFORGE_UPDATER_ACTIVATED' "$dmg"
  grep -q 'createUpdaterArtifacts' "$dmg"
  grep -q 'TAURI_SIGNING_PRIVATE_KEY' "$dmg"
  grep -q 'SCHNEEFORGE_UPDATER_PUBKEY' "$dmg"

  # PR required CI must stay secret-free.
  run grep -q 'TAURI_SIGNING_PRIVATE_KEY' .github/workflows/check.yml
  [ "$status" -ne 0 ]
}


# --- GUI updater signed-version binding security contract ---

@test "GUI updater requires version-bound signatures and Tauri CLI 2.11.5" {
  dmg=scripts/ci/build-release-macos-dmg.sh
  conf=apps/desktop/src-tauri/tauri.conf.json

  grep -q '^TAURI_CLI_VERSION="2.11.5"$' "$dmg"
  grep -q '^TAURI_CLI_SHA256="7734f1d942dbe6e5fea91c1575452f4bf2cc942e6902f2d9d78513baa8527b24"$' "$dmg"

  python3 - "$conf" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    conf = json.load(f)
updater = conf["plugins"]["updater"]
assert updater["requireSignedVersion"] is True, updater
assert updater["pubkey"] == "", "static config must not ship a placeholder/test trust root"
PY

  lock=apps/desktop/src-tauri/Cargo.lock
  python3 - "$lock" <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
def version(name):
    m = re.search(r'\[\[package\]\]\nname = "' + re.escape(name) + r'"\nversion = "([^"]+)"', text)
    assert m, name
    return m.group(1)

def at_least_stable(value, minimum):
    without_build = value.split("+", 1)[0]
    release, separator, _prerelease = without_build.partition("-")
    parts = release.split(".")
    assert len(parts) == 3 and all(part.isdigit() for part in parts), value
    numeric = tuple(int(part) for part in parts)
    return numeric > minimum or (numeric == minimum and not separator)

# Guard the comparator itself: lexical string ordering would incorrectly
# accept 2.9.0 as newer than 2.11.5, and the exact floor must reject prereleases.
assert not at_least_stable("2.9.0", (2, 11, 5))
assert not at_least_stable("2.11.5-rc.1", (2, 11, 5))
assert at_least_stable("2.11.5", (2, 11, 5))
assert at_least_stable("2.12.0", (2, 11, 5))

tauri = version("tauri")
updater = version("tauri-plugin-updater")
assert at_least_stable(tauri, (2, 11, 5)), tauri
assert at_least_stable(updater, (2, 12, 0)), updater
PY
}

# The permission gate lives in repository/org Settings, not YAML permissions.
# Ensure failures remain red and provide a human recovery path in both jobs.
@test "scheduled dependency update workflows explain blocked PR creation" {
  flake=.github/workflows/update.yml
  installer=.github/workflows/upstream-nix-installer.yml

  grep -Fq '  pull-requests: write' "$flake"
  grep -Fq '  pull-requests: write' "$installer"
  grep -Fq 'id: flake_update' "$flake"
  grep -Fq "steps.flake_update.outcome == 'failure'" "$flake"
  grep -Fq 'If GitHub Actions cannot create pull requests' "$flake"
  grep -Fq 'Avoid duplicate branches and PRs' "$flake"

  grep -Fq 'id: bump_pr' "$installer"
  grep -Fq "steps.bump_pr.outcome == 'failure'" "$installer"
  grep -Fq 'Inspect the branch push and gh pr create log' "$installer"
  grep -Fq 'Before opening a recovery PR manually' "$installer"
  grep -Fq 'do not auto-merge' "$installer"
}


# Regression: a rerun must never force-push over a reviewed/manual recovery branch.
@test "installer bump branch is created once, reused without rewrite, and rejects hash drift" {
  fixture="$(mktemp -d)"
  work="$fixture/work"
  remote="$fixture/remote.git"
  helper="$PWD/scripts/ci/prepare-upstream-bump-branch.sh"
  manifest=bootstrap-manifest.toml
  branch=bump/nix-installer-2.35.3
  msg="$fixture/message.txt"

  git init -q --bare "$remote"
  git init -q "$work"
  git -C "$work" config user.name test-bump
  git -C "$work" config user.email test-bump@example.invalid
  git -C "$work" config commit.gpgsign false
  printf 'old manifest\n' > "$work/$manifest"
  git -C "$work" add "$manifest"
  git -C "$work" commit -qm "seed manifest"
  git -C "$work" branch -M develop
  git -C "$work" remote add origin "$remote"
  git -C "$work" push -q origin develop
  printf 'verified version and hashes\n' > "$work/$manifest"
  printf 'bump(nix-installer): 2.35.3\n' > "$msg"

  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$work" "$helper" "$manifest" "$branch" "$msg"
  [ "$status" -eq 0 ]
  initial="$(git --git-dir="$remote" rev-parse "refs/heads/$branch")"

  git -C "$work" checkout -q develop
  printf 'verified version and hashes\n' > "$work/$manifest"
  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$work" "$helper" "$manifest" "$branch" "$msg"
  [ "$status" -eq 0 ]
  [ "$(git --git-dir="$remote" rev-parse "refs/heads/$branch")" = "$initial" ]
  [ "$(git -C "$work" branch --show-current)" = develop ]

  printf 'different upstream hash\n' > "$work/$manifest"
  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$work" "$helper" "$manifest" "$branch" "$msg"
  [ "$status" -ne 0 ]
  [[ "$output" == *"differs from freshly verified"* ]]
  [ "$(git --git-dir="$remote" rev-parse "refs/heads/$branch")" = "$initial" ]

  # The verified manifest alone is insufficient: an unrelated file in the
  # reviewed branch must fail closed rather than be silently reused.
  git -C "$work" checkout -q -- "$manifest"
  git -C "$work" checkout -q "$branch"
  printf 'unexpected file\n' > "$work/unrelated.txt"
  git -C "$work" add unrelated.txt
  git -C "$work" commit -qm "add unrelated change"
  git -C "$work" push -q origin "$branch"
  changed_head="$(git --git-dir="$remote" rev-parse "refs/heads/$branch")"
  git -C "$work" checkout -q develop
  printf 'verified version and hashes\n' > "$work/$manifest"
  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$work" "$helper" "$manifest" "$branch" "$msg"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Unexpected files or changes"* ]]
  [ "$(git --git-dir="$remote" rev-parse "refs/heads/$branch")" = "$changed_head" ]
  rm -rf "$fixture"
}

@test "installer bump branch reuse works from a shallow Actions checkout" {
  fixture="$(mktemp -d)"
  remote="$fixture/remote.git"
  source="$fixture/source"
  shallow="$fixture/shallow"
  helper="$PWD/scripts/ci/prepare-upstream-bump-branch.sh"
  msg="$fixture/message.txt"
  manifest=bootstrap-manifest.toml
  branch=bump/nix-installer-2.35.3

  git init -q --bare "$remote"
  git init -q "$source"
  git -C "$source" config user.name test-bump
  git -C "$source" config user.email test-bump@example.invalid
  git -C "$source" config commit.gpgsign false
  printf 'old manifest\n' > "$source/$manifest"
  git -C "$source" add "$manifest"
  git -C "$source" commit -qm 'seed'
  git -C "$source" branch -M develop
  git -C "$source" remote add origin "$remote"
  git -C "$source" push -q origin develop

  printf 'verified version and hashes\n' > "$source/$manifest"
  printf 'bump(nix-installer): 2.35.3\n' > "$msg"
  bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$source" "$helper" "$manifest" "$branch" "$msg"
  previous="$(git --git-dir="$remote" rev-parse "refs/heads/$branch")"

  # file:// transports depth correctly; a local path alone ignores --depth.
  git clone -q --depth 1 --branch develop "file://$remote" "$shallow"
  printf 'verified version and hashes\n' > "$shallow/$manifest"
  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$shallow" "$helper" "$manifest" "$branch" "$msg"
  [ "$status" -eq 0 ]
  [[ "$output" == *"preserving remote commits and PR review"* ]]
  [ "$(git --git-dir="$remote" rev-parse "refs/heads/$branch")" = "$previous" ]
  [ "$(git -C "$shallow" branch --show-current)" = develop ]

  rm -rf "$fixture"
}

@test "scheduled installer workflow cannot overwrite an existing review branch or PR body" {
  workflow=.github/workflows/upstream-nix-installer.yml
  grep -Fq 'prepare-upstream-bump-branch.sh' "$workflow"
  grep -Fq 'ensure-installer-bump-pr.sh' "$workflow"
  # A rejected PR must be detected before the branch helper can push it.
  run python3 - "$workflow" <<'PY'
import pathlib
import sys
workflow = pathlib.Path(sys.argv[1]).read_text()
assert workflow.index('ensure-installer-bump-pr.sh --preflight') < workflow.index('prepare-upstream-bump-branch.sh')
PY
  [ "$status" -eq 0 ]
  grep -Fq 'preserving its current body' scripts/ci/ensure-installer-bump-pr.sh
  run grep -E -- 'git push --force|git checkout -B|gh pr edit' "$workflow"
  [ "$status" -ne 0 ]
}


@test "installer bump fails closed when branch names or remote discovery are invalid" {
  fixture="$(mktemp -d)"
  work="$fixture/work"
  helper="$PWD/scripts/ci/prepare-upstream-bump-branch.sh"
  msg="$fixture/message.txt"

  git init -q "$work"
  git -C "$work" config user.name test-bump
  git -C "$work" config user.email test-bump@example.invalid
  printf 'verified version and hashes\n' > "$work/bootstrap-manifest.toml"
  printf 'bump message\n' > "$msg"

  # Reject unexpected branches before any Git or network operation.
  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$work" "$helper" bootstrap-manifest.toml 'bump/nix-installer-2.35.3-malicious' "$msg"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Refusing unexpected bump branch"* ]]
  [ "$(git -C "$work" branch --list | wc -l)" -eq 0 ]

  # Do not treat origin failures as absence of a branch (and push anyway).
  git -C "$work" remote add origin "$fixture/missing-origin.git"
  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$work" "$helper" bootstrap-manifest.toml bump/nix-installer-2.35.3 "$msg"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Cannot inspect remote branch"* ]]
  [ "$(git -C "$work" branch --list | wc -l)" -eq 0 ]

  rm -rf "$fixture"
}


# A workflow_dispatch run on main/feature must not publish its unrelated
# ancestry as a legitimate installer bump PR targeting develop.
@test "installer bump rejects workflow_dispatch refs outside develop" {
  fixture="$(mktemp -d)"
  remote="$fixture/remote.git"
  work="$fixture/work"
  helper="$PWD/scripts/ci/prepare-upstream-bump-branch.sh"
  msg="$fixture/message.txt"

  git init -q --bare "$remote"
  git init -q "$work"
  git -C "$work" config user.name test-bump
  git -C "$work" config user.email test-bump@example.invalid
  git -C "$work" config commit.gpgsign false
  printf 'old\n' > "$work/bootstrap-manifest.toml"
  git -C "$work" add bootstrap-manifest.toml
  git -C "$work" commit -qm seed
  git -C "$work" branch -M develop
  git -C "$work" remote add origin "$remote"
  git -C "$work" push -q origin develop

  git -C "$work" checkout -qb manual-preview
  printf 'unrelated feature\n' > "$work/unrelated.txt"
  git -C "$work" add unrelated.txt
  git -C "$work" commit -qm 'unrelated feature'
  printf 'verified version and hashes\n' > "$work/bootstrap-manifest.toml"
  printf 'bump(nix-installer): 2.35.4\n' > "$msg"

  run bash -c 'cd "$1" && bash "$2" "$3" "$4" "$5"' \
    _ "$work" "$helper" bootstrap-manifest.toml bump/nix-installer-2.35.4 "$msg"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Installer bump must start at current origin/develop HEAD"* ]]
  run git --git-dir="$remote" rev-parse --verify refs/heads/bump/nix-installer-2.35.4
  [ "$status" -ne 0 ]
  [ "$(git -C "$work" branch --show-current)" = manual-preview ]

  rm -rf "$fixture"
}


# PR listing is a remote API request, not a reliable zero-or-one predicate.
# A failed lookup must never cascade into PR creation on a reviewed branch.
@test "installer bump PR lookup failure is fail-closed and successful retries are idempotent" {
  export GITHUB_REPOSITORY=Lamy210/nix_setting
  fixture="$(mktemp -d)"
  mkdir -p "$fixture/bin"
  body="$fixture/body.md"
  calls="$fixture/calls.log"
  helper="$PWD/scripts/ci/ensure-installer-bump-pr.sh"
  printf 'review acceptance checklist\n' > "$body"

  cat > "$fixture/bin/gh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$GH_CALLS"
if [ "$1" = api ]; then
  if [ "$GH_LIST_FAIL" = 1 ]; then
    exit 43
  fi
  # Simulate a fork-owned same-name PR: an unqualified query returns it,
  # but the repository-owner-qualified REST head filter excludes it.
  if [ "${GH_FOREIGN_ONLY:-0}" = 1 ]; then
    if [[ "$*" == *'head=Lamy210%3Abump/nix-installer-2.35.3'* ]]; then
      printf ''
    else
      printf '999:CLOSED'
    fi
  else
    printf '%s' "$GH_LIST_RESULT"
  fi
elif [ "$1" = pr ] && [ "$2" = create ]; then
  echo 'created'
else
  exit 44
fi
SH
  chmod +x "$fixture/bin/gh"

  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=1 GH_LIST_RESULT="" \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Cannot list existing installer bump PRs"* ]]
  [ "$(wc -l < "$calls")" -eq 1 ]
  grep -Fq 'api --paginate repos/Lamy210/nix_setting/pulls?state=all&head=Lamy210%3Abump/nix-installer-2.35.3&base=develop&per_page=100' "$calls"
  grep -Fq -- '--jq' "$calls"

  : > "$calls"
  run env -u GITHUB_REPOSITORY PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 GH_LIST_RESULT="" \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Missing or invalid GITHUB_REPOSITORY"* ]]
  [ ! -s "$calls" ]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 GH_LIST_RESULT=244:OPEN \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PR #244 already exists; preserving its current body"* ]]
  [ "$(wc -l < "$calls")" -eq 1 ]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 GH_LIST_RESULT="" \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
  [ "$status" -eq 0 ]
  [[ "$output" == *"created"* ]]
  [ "$(wc -l < "$calls")" -eq 2 ]
  grep -Fq 'pr create --base develop --head bump/nix-installer-2.35.3' "$calls"

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 GH_LIST_RESULT="" \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3-extra "$body"
  [ "$status" -ne 0 ]
  [ ! -s "$calls" ]


  # The read-only preflight must not create or push anything, even for
  # a brand-new version. It must fail for reviewed/rejected versions.
  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 GH_LIST_RESULT="" \
    bash "$helper" --preflight 2.35.3 bump/nix-installer-2.35.3
  [ "$status" -eq 0 ]
  [[ "$output" == *"branch preparation may proceed"* ]]
  [ "$(wc -l < "$calls")" -eq 1 ]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 GH_LIST_RESULT=244:CLOSED \
    bash "$helper" --preflight 2.35.3 bump/nix-installer-2.35.3
  [ "$status" -ne 0 ]
  [[ "$output" == *"refusing to recreate"* ]]
  [ "$(wc -l < "$calls")" -eq 1 ]

  # A fork-owned PR with the same branch name must not suppress ours.
  # The fake returns the foreign closed PR unless head=OWNER:BRANCH is used.
  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 GH_LIST_RESULT="" GH_FOREIGN_ONLY=1 \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
  [ "$status" -eq 0 ]
  [[ "$output" == *"created"* ]]
  [ "$(wc -l < "$calls")" -eq 2 ]

  # A rejected or already merged bump must never be silently re-created.
  for previous_state in CLOSED MERGED; do
    : > "$calls"
    run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 \
      GH_LIST_RESULT="244:$previous_state" \
      bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
    [ "$status" -ne 0 ]
    [[ "$output" == *"PR #244 is $previous_state; refusing to recreate"* ]]
    [ "$(wc -l < "$calls")" -eq 1 ]
  done

  # Ambiguous or malformed API responses are never "no matching PR".
  multi_result=$(cat <<'ROWS'
244:OPEN
243:CLOSED
ROWS
)
  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 \
    GH_LIST_RESULT="$multi_result" \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Multiple installer bump PRs"* ]]
  [ "$(wc -l < "$calls")" -eq 1 ]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" GH_CALLS="$calls" GH_LIST_FAIL=0 \
    GH_LIST_RESULT=not-a-number:OPEN \
    bash "$helper" 2.35.3 bump/nix-installer-2.35.3 "$body"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Unexpected installer bump PR lookup response"* ]]
  [ "$(wc -l < "$calls")" -eq 1 ]

  rm -rf "$fixture"
}
# The managed Nix full lifecycle gate must distinguish container provisioning
# errors from real Nix lifecycle failures and must not idle for 300 seconds
# after the disposable container exits.
@test "managed Nix E2E requires verified image and reports boot failures" {
  fixture="$(mktemp -d)"
  mkdir -p "$fixture/bin"
  helper="$PWD/scripts/ci/start-managed-nix-e2e-container.sh"
  calls="$fixture/calls.log"

  cat > "$fixture/bin/docker" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_CALLS"
case "$1" in
  rm) exit 0 ;;
  image)
    if [ "$MOCK_MODE" = missing ]; then
      exit 1
    fi
    echo "sha256:mock-verified-image"
    ;;
  run)
    if [ "$MOCK_MODE" = runfail ]; then
      echo "mock docker daemon unavailable" >&2
      exit 61
    fi
    echo mock-container-id
    ;;
  exec)
    if [ "$MOCK_MODE" = ready ]; then exit 0; fi
    exit 127
    ;;
  inspect) echo false ;;
  logs) echo "mock systemd boot diagnostic" >&2 ;;
  *) exit 42 ;;
esac
SH
  chmod +x "$fixture/bin/docker"

  run env PATH="$fixture/bin:$PATH" MOCK_CALLS="$calls" MOCK_MODE=missing \
    bash "$helper" schneeforge-e2e-bats ubuntu:24.04
  [ "$status" -ne 0 ]
  [[ "$output" == *"Verified Canonical systemd image not prepared"* ]]
  run grep -Fq 'run -d' "$calls"
  [ "$status" -ne 0 ]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" MOCK_CALLS="$calls" MOCK_MODE=exited \
    bash "$helper" schneeforge-e2e-bats ubuntu:24.04
  [ "$status" -ne 0 ]
  [[ "$output" == *"exited before systemd became ready"* ]]
  [[ "$output" == *"mock systemd boot diagnostic"* ]]
  grep -Fq 'image inspect --format' "$calls"
  grep -Fq 'run -d --privileged' "$calls"
  grep -Fq 'inspect --format' "$calls"
  grep -Fq 'logs --tail 160' "$calls"

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" MOCK_CALLS="$calls" MOCK_MODE=ready \
    bash "$helper" schneeforge-e2e-bats ubuntu:24.04
  [ "$status" -eq 0 ]
  grep -Fq 'image inspect --format' "$calls"
  grep -Fq 'exec schneeforge-e2e-bats' "$calls"
  run grep -Fq 'logs --tail' "$calls"
  [ "$status" -ne 0 ]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" MOCK_CALLS="$calls" MOCK_MODE=runfail \
    bash "$helper" schneeforge-e2e-bats ubuntu:24.04
  [ "$status" -ne 0 ]
  [[ "$output" == *"mock docker daemon unavailable"* ]]
  [[ "$output" == *"Could not start managed Nix E2E container"* ]]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" MOCK_CALLS="$calls" MOCK_MODE=ready \
    bash "$helper" schneeforge-e2e-bats ubuntu:22.04
  [ "$status" -ne 0 ]
  [[ "$output" == *"requires Ubuntu 24.04"* ]]
  run grep -Fq 'run -d' "$calls"
  [ "$status" -ne 0 ]

  : > "$calls"
  run env PATH="$fixture/bin:$PATH" MOCK_CALLS="$calls" MOCK_MODE=ready bash "$helper"
  [ "$status" -eq 2 ]
  [ ! -s "$calls" ]
  rm -rf "$fixture"
}

@test "Canonical cloud image preparation is signed, pinned and fails closed" {
  script=scripts/ci/prepare-managed-nix-e2e-image.sh
  workflow=.github/workflows/check.yml
  grep -Fq 'release-20261027' "$script"
  grep -Fq 'D2EB44626FDDC30B513D5BB71A5D6C4C7DB87C81' "$script"
  grep -Fq 'SHA256SUMS.gpg' "$script"
  grep -Fq 'gpgv --status-fd' "$script"
  grep -Fq 'sha256sum --check --status' "$script"
  grep -Fq 'docker import' "$script"
  grep -Fq 'test ! -e /nix' "$script"
  grep -Fq 'SCHNEEFORGE_CI_RUNNER_ENVIRONMENT' "$script"
  grep -Fq 'runner.environment' "$workflow"
  grep -Fq 'prepare-managed-nix-e2e-image.sh' "$workflow"
  grep -Fq 'SCHNEEFORGE_E2E_SYSTEMD_IMAGE' "$workflow"
  grep -Fq 'gh attestation verify' "$script"
  grep -Fq 'signer-workflow Lamy210/nix_setting/.github/workflows/managed-nix-e2e-image.yml' "$script"
  grep -Fq 'actions/attest@1e69f48acb82d1966a394da916b4c1698aa569d6' .github/workflows/managed-nix-e2e-image.yml
  grep -Fq "if: github.ref == 'refs/heads/develop'" .github/workflows/managed-nix-e2e-image.yml
  grep -Fq 'id-token: write' .github/workflows/managed-nix-e2e-image.yml
  run grep -F 'apt-get' scripts/ci/start-managed-nix-e2e-container.sh
  [ "$status" -ne 0 ]
}

@test "systemd E2E image preparation rejects self-hosted runners and mutable tags" {
  script=scripts/ci/prepare-managed-nix-e2e-image.sh
  run env GITHUB_ACTIONS=true SCHNEEFORGE_CI_RUNNER_ENVIRONMENT=self-hosted bash "$script"
  [ "$status" -ne 0 ]
  [[ "$output" == *"restricted to disposable GitHub-hosted runners"* ]]

  run env GITHUB_ACTIONS=false SCHNEEFORGE_E2E_SYSTEMD_IMAGE=ghcr.io/lamy210/nix-setting-managed-nix-e2e:latest bash "$script"
  [ "$status" -ne 0 ]
  [[ "$output" == *"pinned by SHA256 digest"* ]]
}


# --- Node host read-only audit: fail-closed error handling (#275 / #304) ---

@test "node host audit exits UNKNOWN when node is absent from PATH" {
  fake_bin="$BATS_TEST_TMPDIR/node-absent"
  mkdir -p "$fake_bin"
  ln -s "$(command -v uname)" "$fake_bin/uname"
  run env PATH="$fake_bin" /bin/bash scripts/security/audit-node-host.sh
  [ "$status" -eq 2 ]
  [[ "$output" == *"Node not found on PATH"* ]]
}

@test "node host audit exits UNKNOWN when executable path probe fails" {
  fake_bin="$BATS_TEST_TMPDIR/node-probe-fails"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/node" <<'NODE'
#!/usr/bin/env bash
if [ "$1" = "-p" ]; then exit 9; fi
printf '%s\n' '{"status":"PASS"}'
NODE
  chmod +x "$fake_bin/node"
  run env PATH="$fake_bin:$PATH" /bin/bash scripts/security/audit-node-host.sh
  [ "$status" -eq 2 ]
  [[ "$output" == *"Cannot resolve the active Node executable"* ]]
}

@test "node host audit rejects non-absolute executable paths" {
  fake_bin="$BATS_TEST_TMPDIR/node-relative-path"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/node" <<'NODE'
#!/usr/bin/env bash
if [ "$1" = "-p" ]; then
  printf '%s\n' 'relative/node'
else
  printf '%s\n' '{"status":"PASS"}'
fi
NODE
  chmod +x "$fake_bin/node"
  run env PATH="$fake_bin:$PATH" /bin/bash scripts/security/audit-node-host.sh
  [ "$status" -eq 2 ]
  [[ "$output" == *"non-absolute executable path"* ]]
}

@test "node host audit strips NODE_OPTIONS and NODE_PATH from both probes" {
  fake_bin="$BATS_TEST_TMPDIR/node-env-isolated"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/node" <<'NODE'
#!/usr/bin/env bash
if [ -n "$NODE_OPTIONS" ] || [ -n "$NODE_PATH" ]; then
  printf '%s\n' 'Node probe inherited an unsafe environment' >&2
  exit 9
fi
if [ "$1" = "-p" ]; then
  printf '%s\n' '/tmp/node-audit-fixture'
else
  printf '%s\n' '{"status":"PASS"}'
fi
NODE
  chmod +x "$fake_bin/node"
  run env NODE_OPTIONS='--require /does-not-exist' NODE_PATH='/tmp/untrusted' PATH="$fake_bin:$PATH" /bin/bash scripts/security/audit-node-host.sh
  [ "$status" -eq 0 ]
  [[ "$output" == *"Active Node is outside /nix/store"* ]]
  [[ "$output" != *"unsafe environment"* ]]
}

@test "node host audit preserves a reported version-floor failure" {
  fake_bin="$BATS_TEST_TMPDIR/node-reported-fail"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/node" <<'NODE'
#!/usr/bin/env bash
if [ "$1" = "-p" ]; then
  printf '%s\n' '/tmp/node-audit-fixture'
  exit 0
fi
printf '%s\n' '{"status":"FAIL"}'
exit 1
NODE
  chmod +x "$fake_bin/node"
  run env PATH="$fake_bin:$PATH" /bin/bash scripts/security/audit-node-host.sh
  [ "$status" -eq 1 ]
  [[ "$output" == *'"status":"FAIL"'* ]]
}

@test "node host audit maps an unexpected runtime probe exit to UNKNOWN" {
  fake_bin="$BATS_TEST_TMPDIR/node-runtime-crashes"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/node" <<'NODE'
#!/usr/bin/env bash
if [ "$1" = "-p" ]; then
  printf '%s\n' '/tmp/node-audit-fixture'
  exit 0
fi
printf '%s\n' 'simulated execution failure' >&2
exit 9
NODE
  chmod +x "$fake_bin/node"
  run env PATH="$fake_bin:$PATH" /bin/bash scripts/security/audit-node-host.sh
  [ "$status" -eq 2 ]
  [[ "$output" == *"Node runtime probe failed unexpectedly"* ]]
}

# Exercise the embedded JS floor comparisons using a real Node interpreter
# with deliberately substituted process.versions test data. This does not
# claim the underlying host binary or shared libraries are patched.
audit_node_version_case() {
  local wanted_node="$1" wanted_brotli="$2" wanted_ares="$3"
  local real_node fake_bin
  real_node="$(command -v node)" || skip "Node interpreter is unavailable on this runner"
  fake_bin="$BATS_TEST_TMPDIR/node-version-boundary"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/node" <<'NODE'
#!/usr/bin/env bash
if [ "$1" = "-p" ]; then
  printf '%s\n' '/tmp/node-audit-fixture'
  exit 0
fi
{
  printf 'Object.defineProperty(process.versions,"node",{value:"%s"});\n' "$AUDIT_CASE_NODE"
  printf 'Object.defineProperty(process.versions,"brotli",{value:"%s"});\n' "$AUDIT_CASE_BROTLI"
  printf 'Object.defineProperty(process.versions,"ares",{value:"%s"});\n' "$AUDIT_CASE_ARES"
  cat
} | "$AUDIT_CASE_REAL_NODE"
NODE
  chmod +x "$fake_bin/node"
  run env PATH="$fake_bin:$PATH" AUDIT_CASE_REAL_NODE="$real_node" AUDIT_CASE_NODE="$wanted_node" AUDIT_CASE_BROTLI="$wanted_brotli" AUDIT_CASE_ARES="$wanted_ares" /bin/bash scripts/security/audit-node-host.sh
}

@test "node host audit accepts the exact patched Node24 dependency floors" {
  audit_node_version_case "24.22.2" "1.2.1" "1.34.9"
  [ "$status" -eq 0 ]
  [[ "$output" == *'"status": "PASS"'* ]]
}

@test "node host audit rejects Node24 below the security version floor" {
  audit_node_version_case "24.22.1" "1.2.1" "1.34.9"
  [ "$status" -eq 1 ]
  [[ "$output" == *'"status": "FAIL"'* ]]
}

@test "node host audit rejects an older Brotli even with patched Node24" {
  audit_node_version_case "24.22.2" "1.2.0" "1.34.9"
  [ "$status" -eq 1 ]
  [[ "$output" == *'"status": "FAIL"'* ]]
}

@test "node host audit rejects an older c-ares even with patched Node24" {
  audit_node_version_case "24.22.2" "1.2.1" "1.34.8"
  [ "$status" -eq 1 ]
  [[ "$output" == *'"status": "FAIL"'* ]]
}

@test "node host audit requires review for a different Node major" {
  audit_node_version_case "22.16.0" "1.2.1" "1.34.9"
  [ "$status" -eq 2 ]
  [[ "$output" == *'"status": "REVIEW"'* ]]
}

# The dpkg-query format is a literal template, not a Bash variable. Both
# GHCR and freshly imported Canonical rootfs paths must retain the escape.
@test "Canonical systemd image verifies package Status without Bash expansion" {
  local prepare_script=scripts/ci/prepare-managed-nix-e2e-image.sh
  # Intentional: dpkg expands the literal ${Status} template, not the shell.
  # shellcheck disable=SC2016
  [ "$(grep -Fc 'dpkg-query -W -f="\${Status}\n"' "$prepare_script")" -eq 2 ]
  run bash -euc 'dpkg-query() { test "$2" = "-f=\${Status}\n"; }; dpkg-query -W -f="\${Status}\n" systemd systemd-sysv'
  [ "$status" -eq 0 ]
}

# Keep active developer recipes and guides aligned with flake-parts outputs.
# Static contract only; this test must never activate the host.
@test "developer commands reference current macOS and Linux flake targets" {
  local root="$BATS_TEST_DIRNAME/.."
  grep -Fq 'darwin-aarch64 = inputs.nix-darwin.lib.darwinSystem' "$root/modules/flake-parts/darwin.nix"
  grep -Fq 'darwin-aarch64 = inputs.home-manager.lib.homeManagerConfiguration' "$root/modules/flake-parts/home.nix"
  grep -Fq 'linux = inputs.home-manager.lib.homeManagerConfiguration' "$root/modules/flake-parts/home.nix"

  local file
  for file in justfile README.md ARCHITECTURE.md docs/switch-guide.md; do
    grep -Fq 'nh darwin switch . -H darwin-aarch64' "$root/$file"
    grep -Fq 'nh home switch . -c linux' "$root/$file"
    run grep -nE '(darwinConfigurations|homeConfigurations)\.macbook-air|[.]#macbook-air|nh switch [.]' "$root/$file"
    [ "$status" -eq 1 ]
  done
  grep -Fq 'nix build .#homeConfigurations.darwin-aarch64.activationPackage' "$root/justfile"
  grep -Fq 'nix build .#darwinConfigurations.darwin-aarch64.system' "$root/justfile"
}
