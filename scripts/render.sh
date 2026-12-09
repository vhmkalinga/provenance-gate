#!/usr/bin/env bash
# Print policy or manifest files with the repository name replaced, so a fork
# enforces its own identity: render.sh owner/repo FILE...
set -euo pipefail
repo=$(tr '[:upper:]' '[:lower:]' <<<"${1:?usage: render.sh owner/repo FILE...}")
shift
for file in "$@"; do
  echo '---'
  sed "s#vhmkalinga/provenance-gate#${repo}#g" "$file"
done
