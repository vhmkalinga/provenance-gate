# Provenance Gate

[![CI](https://github.com/vhmkalinga/provenance-gate/actions/workflows/ci.yml/badge.svg)](https://github.com/vhmkalinga/provenance-gate/actions/workflows/ci.yml)
[![Release](https://github.com/vhmkalinga/provenance-gate/actions/workflows/release.yml/badge.svg)](https://github.com/vhmkalinga/provenance-gate/actions/workflows/release.yml)

A container supply chain where the cluster decides what runs. CI produces an SBOM, scans it, signs the image without any stored keys and attaches build provenance. Kubernetes then refuses any image that is unsigned, modified after signing, built somewhere else, or carrying fixable critical CVEs.

```mermaid
flowchart LR
  subgraph CI[GitHub Actions]
    B[Build and push] --> S[Syft SBOM] --> G[Grype scan] --> Q{CVE gate}
    Q -->|pass| K[cosign sign<br/>keyless OIDC]
    K --> A[Attest SBOM<br/>and scan]
    A --> P[SLSA L3 provenance<br/>isolated generator]
  end
  P --> R[(GHCR<br/>image + signatures<br/>+ attestations)]
  K -.certificate.-> F[Fulcio / Rekor<br/>transparency log]
  R --> Y{Kyverno<br/>admission}
  F -.-> Y
  Y -->|all checks pass| RUN[Pod runs, pinned to digest]
  Y -->|any check fails| NO[Request refused]
```

## The demo

Every push to `main` builds a fresh kind cluster with Kyverno and tries four deployments. The log goes into the run summary.

| Attempt | What it is | Result |
| --- | --- | --- |
| The release | Signed by `build-sign.yml` on `main`, clean scan, SBOM, SLSA provenance | Admitted, tag rewritten to its digest |
| Tampered | The release image plus one extra layer, pushed to the same registry | Refused: no valid signature for that digest |
| Signed but vulnerable | Built and signed by the real pipeline, but its signed scan lists critical CVEs | Refused: scan attestation fails the policy |
| Unverified registry | `nginx` from Docker Hub | Refused: only the release registry is allowed |

The vulnerable case is the interesting one. A signature proves where an image came from, not that it is safe. The cluster reads the signed scan result too, so an image that slipped past CI (for example, through a report-only override) is still stopped.

To run the same demo against your own cluster after a release has published images:

```bash
helm install kyverno kyverno --repo https://kyverno.github.io/kyverno/ --version 3.10.0 -n kyverno --create-namespace --wait
```

```bash
export REPOSITORY=vhmkalinga/provenance-gate IMAGE_TAG=<release commit SHA> GHCR_USER=<github user> GHCR_TOKEN=<token with read:packages>
export VULNERABLE_IMAGE=ghcr.io/vhmkalinga/provenance-gate/vulnerable-demo:$IMAGE_TAG
export TAMPERED_IMAGE=ghcr.io/vhmkalinga/provenance-gate/tampered:$IMAGE_TAG
scripts/demo.sh
```

## What the cluster checks

All four checks are in [verify-supply-chain.yaml](policies/verify-supply-chain.yaml) and apply to the image digest, never the tag.

1. **Signature.** Keyless cosign signature whose Fulcio certificate says it came from `.github/workflows/build-sign.yml` on `refs/heads/main` of this repository, issued through GitHub OIDC and recorded in Rekor.
2. **SBOM.** An SPDX attestation from Syft, signed by the same identity.
3. **Vulnerabilities.** A signed Grype report with zero critical findings that have a fix available.
4. **Provenance.** SLSA v0.2 provenance from the [SLSA GitHub generator](https://github.com/slsa-framework/slsa-github-generator), stating the image was built from this repository's `main` branch.

[require-trusted-registry.yaml](policies/require-trusted-registry.yaml) closes the obvious gap: `verifyImages` only examines images that match its references, so without it any image from another registry would skip verification. That rule has offline tests in [policies/tests](policies/tests), including a look-alike repository name and an image hidden in an init container.

Both policies apply only to namespaces labelled `supply-chain/enforce: "true"`, so cluster add-ons keep working.

## What is inside

| Area | Implementation | Where |
| --- | --- | --- |
| Pipeline | Build, SBOM, scan, gate, sign, attest, verify in one reusable workflow | [build-sign.yml](.github/workflows/build-sign.yml) |
| Provenance and demo | SLSA generator, `slsa-verifier`, kind with Kyverno | [release.yml](.github/workflows/release.yml) |
| Pull requests | Same SBOM and CVE gate, nothing published | [ci.yml](.github/workflows/ci.yml) |
| Policies | Kyverno `verifyImages` and a registry allowlist with CLI tests | [policies](policies) |
| CVE rule | One definition used by CI ([cve-gate.sh](scripts/cve-gate.sh)) and mirrored in the admission policy | [scripts](scripts) |
| Workload | Small zero-dependency Node.js service on a distroless, non-root image | [src](src), [Dockerfile](Dockerfile) |

The reasoning behind the choices is in [design decisions](docs/decisions.md), and what this does and does not defend against is in the [threat model](docs/threat-model.md).

## Check a release yourself

```bash
cosign verify ghcr.io/vhmkalinga/provenance-gate:<sha> \
  --certificate-identity https://github.com/vhmkalinga/provenance-gate/.github/workflows/build-sign.yml@refs/heads/main \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

```bash
cosign verify-attestation ghcr.io/vhmkalinga/provenance-gate:<sha> --type vuln \
  --certificate-identity https://github.com/vhmkalinga/provenance-gate/.github/workflows/build-sign.yml@refs/heads/main \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  | jq -r .payload | base64 -d | jq '.predicate.scanner.result.matches | length'
```

```bash
slsa-verifier verify-image ghcr.io/vhmkalinga/provenance-gate@sha256:<digest> \
  --source-uri github.com/vhmkalinga/provenance-gate --source-branch main
```

## Forking

The repository name is written into the policies, so a fork trusts only its own builds. [render.sh](scripts/render.sh) substitutes your `owner/repo`, and the demo does this automatically from `GITHUB_REPOSITORY`. If the GHCR packages are private, the cluster needs a pull secret named `ghcr-pull` in both the `kyverno` and `shop` namespaces, which the demo script creates.
