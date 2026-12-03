#!/usr/bin/env bash
set -euo pipefail

report=$(mktemp)
trap 'rm -f "$report"' EXIT

if RUST_LOG=warn cargo audit --file Cargo.lock --deny warnings --json > "$report"; then
  echo 'Cargo.lock passed the strict RustSec audit.'
  exit 0
else
  audit_status=$?
fi

cat "$report"
if [[ "$audit_status" != 1 ]]; then
  exit "$audit_status"
fi

# Cargo.lock includes optional WebDriver dependencies. Keep the full strict
# scan and allow only the existing WebDriver cookie finding on pull requests.
if ! findings=$(jq -e -c -s '
  def finding: [.advisory.id, .package.name, .package.version];
  select(length == 1) | .[0] |
  select((.vulnerabilities.list | type) == "array" and (.warnings | type) == "object") |
  select(.vulnerabilities.count == (.vulnerabilities.list | length)) |
  [.vulnerabilities.list[] | ["vulnerability", finding]] +
  [.warnings | to_entries[] | .key as $kind | .value[] | [$kind, finding]]
' "$report"); then
  exit "$audit_status"
fi

cookie='["vulnerability", ["RUSTSEC-2026-0594", "cookie", "0.16.2"]]'
if [[ "${GITHUB_EVENT_NAME:-}" == pull_request ]] &&
  jq -e --argjson cookie "$cookie" '. == [$cookie]' <<< "$findings" > /dev/null; then
  echo '::warning title=Temporary Cargo audit exception::The WebDriver cookie finding is allowed on pull requests while patched upstream crates await publication. Main and release audits remain strict.'
  exit 0
fi

if jq -e --argjson cookie "$cookie" 'any(.[]; . == $cookie)' <<< "$findings" > /dev/null; then
  echo "::error title=Upgrade Fantoccini to remove cookie 0.16::Upgrade webdriver to cookie 0.18.3 or later and publish a Fantoccini release that uses the updated webdriver crate. Raise the Fantoccini minimum version in rust/Cargo.toml, update Cargo.lock, remove the cookie exception and rerun CI."
fi

exit "$audit_status"
