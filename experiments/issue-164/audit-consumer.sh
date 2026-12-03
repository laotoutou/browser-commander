#!/usr/bin/env bash
# Audit a fresh installation of the packed package, without the repository lock.
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
consumer_dir=$(mktemp -d)
trap 'rm -rf "$consumer_dir"' EXIT

cd "$repo_root/js"
npm pack --ignore-scripts --pack-destination "$consumer_dir" --json > "$consumer_dir/pack.json"
tarball=$(node -e 'console.log(JSON.parse(require("node:fs").readFileSync(process.argv[1], "utf8"))[0].filename)' "$consumer_dir/pack.json")

cd "$consumer_dir"
printf '%s\n' '{"name":"browser-commander-consumer-audit","version":"1.0.0","private":true}' > package.json
# Lifecycle scripts and native builds are unnecessary for dependency resolution.
npm install --package-lock-only --ignore-scripts --omit=dev --no-audit "$consumer_dir/$tarball"
node -e 'const lock = require("./package-lock.json"); for (const [path, entry] of Object.entries(lock.packages)) { if (path.endsWith("/command-stream")) console.log(`${path}: ${entry.version}`); }'

if npm audit --package-lock-only --omit=dev --audit-level=high --json > audit.json; then
  cat audit.json
  exit 0
else
  audit_status=$?
fi
cat audit.json

# npm overrides apply only to the project root. Until Command Stream publishes
# its patch, a fresh consumer resolves the vulnerable pin despite our override.
if [[ "$audit_status" == 1 ]] && bash "$repo_root/experiments/issue-164/is-command-stream-audit-blocker.sh"; then
  if [[ "${GITHUB_EVENT_NAME:-}" == pull_request ]]; then
    echo '::warning title=Known packed-consumer audit finding::Allowing only GHSA-ghv9-86vm-4v8m from Command Stream 3.0.0 on pull requests while the patched npm release is pending. Main and release audits remain strict.'
    exit 0
  fi
  echo '::error title=Publish the Command Stream npm fix::Merge and publish the npm 3.0.1 release from https://github.com/link-foundation/command-stream/pull/244. Bump Command Stream to at least 3.0.1 in js/package.json, remove the cross-spawn override and the temporary packed-consumer audit exception, regenerate js/package-lock.json, and rerun CI.'
fi
exit "$audit_status"
