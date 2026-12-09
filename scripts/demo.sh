#!/usr/bin/env bash
# Install the policies into the current kubectl context, then try four deploys:
# one that should be admitted and three that should be refused.
#
# Needs Kyverno running in the cluster and these variables:
#   REPOSITORY        owner/repo on GitHub
#   IMAGE_TAG         tag of the signed release image
#   VULNERABLE_IMAGE  signed image whose attested scan has critical CVEs
#   TAMPERED_IMAGE    signed image with an extra layer, pushed unsigned
#   GHCR_USER, GHCR_TOKEN  credentials that can read the packages
set -euo pipefail
cd "$(dirname "$0")/.."

: "${REPOSITORY:?}" "${IMAGE_TAG:?}" "${VULNERABLE_IMAGE:?}" "${TAMPERED_IMAGE:?}" "${GHCR_USER:?}" "${GHCR_TOKEN:?}"
repo=$(tr '[:upper:]' '[:lower:]' <<<"$REPOSITORY")

bold=$'\e[1m' green=$'\e[32m' red=$'\e[31m' reset=$'\e[0m'
step() { printf '\n%s== %s%s\n' "$bold" "$*" "$reset"; }
failures=0

pull_secret() {
  kubectl -n "$1" create secret docker-registry ghcr-pull \
    --docker-server=ghcr.io --docker-username="$GHCR_USER" --docker-password="$GHCR_TOKEN" \
    --dry-run=client -o yaml | kubectl apply -f -
}

# Server-side dry run sends the request through admission without creating
# anything, so a refused image is never pulled or scheduled.
expect_refused() {
  local label=$1 image=$2 output
  step "Deploy $label: $image"
  # The overrides satisfy the namespace's restricted Pod Security level, so
  # only the Kyverno policies can be the reason for a refusal.
  local overrides
  overrides=$(jq -cn --arg image "$image" '{spec: {
    securityContext: {runAsNonRoot: true, runAsUser: 65532, seccompProfile: {type: "RuntimeDefault"}},
    containers: [{name: "probe", image: $image,
      securityContext: {allowPrivilegeEscalation: false, capabilities: {drop: ["ALL"]}}}]}}')
  if output=$(kubectl -n shop run probe --image="$image" --restart=Never --overrides="$overrides" --dry-run=server 2>&1); then
    printf '%sADMITTED (this should have been refused)%s\n%s\n' "$red" "$reset" "$output"
    failures=$((failures + 1))
  elif grep -q 'admission webhook' <<<"$output"; then
    printf '%sREFUSED by the cluster%s\n%s\n' "$green" "$reset" "$output"
  else
    printf '%sFAILED for a reason other than policy%s\n%s\n' "$red" "$reset" "$output"
    failures=$((failures + 1))
  fi
}

step "Install policies for $repo"
pull_secret kyverno
scripts/render.sh "$repo" policies/require-trusted-registry.yaml policies/verify-supply-chain.yaml | kubectl apply -f -
kubectl wait --for=condition=Ready clusterpolicy/require-trusted-registry clusterpolicy/verify-supply-chain --timeout=120s

kubectl apply -f k8s/namespace.yaml
pull_secret shop

step "Deploy the signed release: ghcr.io/$repo:$IMAGE_TAG"
scripts/render.sh "$repo" k8s/deployment.yaml | sed "s/IMAGE_TAG/$IMAGE_TAG/" | kubectl apply -f -
kubectl -n shop rollout status deployment/provenance-gate --timeout=180s
printf '%sADMITTED and running.%s Kyverno pinned the tag to: %s\n' "$green" "$reset" \
  "$(kubectl -n shop get deployment provenance-gate -o jsonpath='{.spec.template.spec.containers[0].image}')"

expect_refused "a tampered copy of the release" "$TAMPERED_IMAGE"
expect_refused "a signed image with critical CVEs" "$VULNERABLE_IMAGE"
expect_refused "an image from outside the release registry" "docker.io/library/nginx:1.27"

step "Result"
if (( failures )); then
  printf '%s%d check(s) did not behave as expected%s\n' "$red" "$failures" "$reset"
  exit 1
fi
printf '%sThe signed release runs. Tampered, vulnerable and unverified images were all refused.%s\n' "$green" "$reset"
