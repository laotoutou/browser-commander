#!/usr/bin/env bash
# Match the single upstream advisory and its two npm metavulnerabilities.
set -euo pipefail

jq -e '
  .packages["node_modules/command-stream"].version == "3.0.0" and
  .packages["node_modules/command-stream"].dependencies["cross-spawn"] == "7.0.6" and
  .packages["node_modules/cross-spawn"].version == "7.0.6"
' package-lock.json > /dev/null && jq -e '
  .auditReportVersion == 2 and (has("error") | not) and
  .metadata.vulnerabilities.high == 0 and
  .metadata.vulnerabilities.critical == 3 and
  ([.vulnerabilities | to_entries[] |
    select(.value.severity == "high" or .value.severity == "critical") |
    [.key, .value.nodes, [.value.via[] | if type == "object" then .url else . end]]
  ] | sort) == [
    ["browser-commander", ["node_modules/browser-commander"], ["command-stream"]],
    ["command-stream", ["node_modules/command-stream"], ["cross-spawn"]],
    ["cross-spawn", ["node_modules/cross-spawn"],
      ["https://github.com/advisories/GHSA-ghv9-86vm-4v8m"]]
  ]
' audit.json > /dev/null
