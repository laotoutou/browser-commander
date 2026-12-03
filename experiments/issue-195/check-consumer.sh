#!/usr/bin/env bash
# Resolve Browser Commander as a library: its own lockfile includes optional dependencies.
set -euo pipefail

crate_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../rust" && pwd)
consumer_dir=$(mktemp -d)
trap 'rm -rf "$consumer_dir"' EXIT

cd "$consumer_dir"
mkdir src
touch src/lib.rs
cat > Cargo.toml <<'MANIFEST'
[package]
name = "browser-commander-audit-consumer"
version = "0.0.0"
edition = "2021"

[dependencies]
MANIFEST
printf 'browser-commander = { path = "%s", default-features = false }\n' "$crate_dir" >> Cargo.toml

cargo generate-lockfile
python3 - <<'PYLOCK'
import tomllib

with open("Cargo.lock", "rb") as lockfile:
    packages = tomllib.load(lockfile)["package"]

minimums = {"cookie": (0, 18, 3), "rusqlite": (0, 41, 1), "libsqlite3-sys": (0, 39, 1)}
for package in packages:
    name = package["name"]
    assert name not in ("fantoccini", "webdriver"), f"Unexpected dependency: {name}"
    if name in minimums:
        version = package["version"]
        assert tuple(map(int, version.split("."))) >= minimums[name], f"{name} {version}"
        print(f"{name} {version}")
assert minimums.keys() <= {package["name"] for package in packages}
PYLOCK

# Use the downstream command. The full repository audit separately denies warnings.
RUST_LOG=warn cargo audit --file Cargo.lock
