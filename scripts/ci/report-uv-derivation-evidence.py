#!/usr/bin/env python3
"""Compare saved Nix derivation graphs; evaluation alone never verifies runtime."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

STORE = re.compile(r"[0123456789abcdfghijklmnpqrsvwxyz]{32}-[A-Za-z0-9+._?=-]+[.]drv")
UV = re.compile(r"uv-[0-9]+[.][0-9]+[.][0-9]+")
LIMIT = 64 * 1024 * 1024


class EvidenceMissing(ValueError):
    pass


def read_bytes(path):
    with path.open("rb") as stream:
        data = stream.read(LIMIT + 1)
    if not data or len(data) > LIMIT:
        raise ValueError("empty or oversized input")
    return data


def digest(value):
    return hashlib.sha256(value).hexdigest()


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON key")
        result[key] = value
    return result


def store_key(value):
    if not isinstance(value, str):
        raise ValueError("invalid derivation path")
    value = value.removeprefix("/nix/store/")
    if not STORE.fullmatch(value):
        raise ValueError("invalid derivation path")
    return value


def graph(path):
    raw = json.loads(read_bytes(path), object_pairs_hook=unique_object)
    if not isinstance(raw, dict):
        raise ValueError("invalid graph object")
    if "version" in raw or "derivations" in raw:
        if type(raw.get("version")) is not int or raw["version"] != 4:
            raise ValueError("unsupported derivation graph format")
        version, records = 4, raw.get("derivations")
    else:
        version, records = 3, raw
    if not isinstance(records, dict) or not records:
        raise ValueError("empty or invalid derivation map")
    normalized = {}
    for key, value in records.items():
        key = store_key(key)
        if key in normalized or not isinstance(value, dict):
            raise ValueError("invalid or duplicate derivation")
        if version == 4:
            if value.get("version") != 4 or not isinstance(value.get("inputs"), dict):
                raise ValueError("invalid v4 derivation")
            inputs = value["inputs"].get("drvs")
        else:
            if value.get("version", 3) != 3:
                raise ValueError("unsupported legacy derivation format")
            inputs = value.get("inputDrvs")
        if not isinstance(inputs, dict):
            raise ValueError("invalid input derivations")
        deps = {}
        for dep, outputs in inputs.items():
            dep = store_key(dep)
            if dep in deps:
                raise ValueError("duplicate input derivation")
            if isinstance(outputs, dict):
                raise EvidenceMissing("dynamic outputs not supported by initial diagnostic")
            if not isinstance(outputs, list) or not outputs or any(
                not isinstance(out, str) or not re.fullmatch(r"[A-Za-z0-9_+-]+", out) for out in outputs
            ):
                raise ValueError("invalid input outputs")
            if len(set(outputs)) != len(outputs):
                raise ValueError("duplicate output")
            deps[dep] = sorted(outputs)
        name = value.get("name")
        if not isinstance(name, str) or not name:
            raise ValueError("missing derivation name")
        if not isinstance(value.get("system"), str):
            raise ValueError("missing derivation system")
        normalized[key] = (name, value["system"], deps)
    return normalized


def inspect(path, shell, lock, expected):
    nodes = graph(path)
    shell = store_key(shell)
    lock_data = read_bytes(lock)
    lock_json = json.loads(lock_data, object_pairs_hook=unique_object)
    if not isinstance(lock_json, dict) or not isinstance(lock_json.get("nodes"), dict) or not lock_json["nodes"]:
        raise ValueError("invalid flake lock")
    visited, todo = set(), [shell]
    candidates = []
    while todo:
        key = todo.pop()
        if key in visited:
            continue
        if key not in nodes:
            raise EvidenceMissing("recursive graph is incomplete")
        visited.add(key)
        name, system, deps = nodes[key]
        if UV.fullmatch(name):
            candidates.append(key)
        todo.extend(deps)
    if nodes[shell][1] != "x86_64-linux":
        raise ValueError("unsupported shell system")
    if len(candidates) != 1:
        raise EvidenceMissing("uv candidate absent or ambiguous")
    key = candidates[0]
    name, system, deps = nodes[key]
    if name != "uv-" + expected or system != "x86_64-linux":
        raise ValueError("unexpected uv version or system")
    # Only opaque identities are emitted. No env, builder, URL, store names,
    # source paths, or arbitrary user-controlled fields leave the input.
    return {
        "lock_sha256": digest(lock_data),
        "shell_identity_sha256": digest(shell.encode()),
        "uv_candidate_identity_sha256": digest(key.encode()),
        "direct_input_identities": sorted(
            digest(json.dumps([dep, outs], separators=(",", ":")).encode())
            for dep, outs in deps.items()
        ),
        "evaluation": "candidate_only",
        "runtime": "not_run",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for side in ("root", "template"):
        parser.add_argument("--" + side + "-graph", type=Path, required=True)
        parser.add_argument("--" + side + "-shell", required=True)
        parser.add_argument("--" + side + "-lock", type=Path, required=True)
    parser.add_argument("--expected-version", default="0.13.5")
    args = parser.parse_args()
    try:
        if not UV.fullmatch("uv-" + args.expected_version):
            raise ValueError("invalid expected version")
        root = inspect(args.root_graph, args.root_shell, args.root_lock, args.expected_version)
        template = inspect(args.template_graph, args.template_shell, args.template_lock, args.expected_version)
        left, right = set(root["direct_input_identities"]), set(template["direct_input_identities"])
        print(json.dumps({
            "root": root, "template": template,
            "same_candidate": root["uv_candidate_identity_sha256"] == template["uv_candidate_identity_sha256"],
            "root_only_inputs": sorted(left - right),
            "template_only_inputs": sorted(right - left),
            "outcome": "unknown", "reason": "runtime_not_verified",
        }, sort_keys=True))
        return 3
    except EvidenceMissing as exc:
        print(json.dumps({"outcome": "unknown", "reason": str(exc)}))
        return 3
    except (OSError, ValueError, TypeError, RecursionError):
        print(json.dumps({"outcome": "failed", "reason": "invalid_input_or_contract"}))
        return 2


if __name__ == "__main__":
    sys.exit(main())
