#!/usr/bin/env bash
# release workflow と PR CI で同一の Linux musl static CLI build を実行する。
# 要件: musl-gcc, readelf と rust toolchain (x86_64-unknown-linux-musl target)。
# v0.2.0-rc.1 で「nix build 産 binary が Nix-less machine で動かない」問題の対策。
set -euo pipefail

if ! command -v musl-gcc >/dev/null; then
  echo "ERROR: musl-gcc is required for the static release build" >&2
  exit 1
fi

cargo build --locked --release -p schneeforge --target x86_64-unknown-linux-musl

BIN="target/x86_64-unknown-linux-musl/release/schneeforge"
"$BIN" --version
"$BIN" doctor >/dev/null

# static ELF であること (INTERP が無い = どんな glibc 環境でも動く)
# Capture readelf's status independently: a failed inspection must not
# be mistaken for an ELF with no interpreter. Avoid grep -q pipe SIGPIPE.
if ! headers="$(readelf -l "$BIN")"; then
  echo "ERROR: could not inspect release CLI program headers" >&2
  exit 1
fi
if grep -q INTERP <<<"$headers"; then
  echo "ERROR: release CLI is not fully static:" >&2
  grep INTERP <<<"$headers" >&2
  exit 1
fi

echo "OK: Linux musl release CLI built and verified"
