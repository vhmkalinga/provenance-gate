#!/usr/bin/env bash
# Wrap a Grype JSON report in the cosign vulnerability predicate
# (https://cosign.sigstore.dev/attestation/vuln/v1). cosign parses the
# predicate file as this structure, so a bare scanner report would lose
# its contents. The full report goes in scanner.result, unfiltered: the
# admission policy decides what is acceptable.
#   usage: vuln-predicate.sh grype.json STARTED FINISHED > predicate.json
set -euo pipefail

report=${1:?usage: vuln-predicate.sh grype.json STARTED FINISHED}
started=${2:?scan start time (RFC 3339)}
finished=${3:?scan finish time (RFC 3339)}
run_url="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-local}/actions/runs/${GITHUB_RUN_ID:-0}"

jq --arg started "$started" --arg finished "$finished" --arg run "$run_url" '{
  invocation: {parameters: null, uri: $run, event_id: ($run | split("/") | last), "builder.id": "github-actions"},
  scanner: {
    uri: ("pkg:github/anchore/grype@" + .descriptor.version),
    version: .descriptor.version,
    db: {uri: "", version: ((.descriptor.db.status.built // .descriptor.db.built // "unknown") | tostring)},
    result: .
  },
  metadata: {scanStartedOn: $started, scanFinishedOn: $finished}
}' "$report"
