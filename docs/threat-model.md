# Threat model

What each control stops, and what it does not.

| Threat | Stopped by | Shown in the demo |
| --- | --- | --- |
| Attacker with registry write access pushes a modified image | Signature check on the digest. They cannot get a Fulcio certificate for this workflow. | Yes, the tampered image |
| Attacker retags a malicious image as a trusted tag | Same. Trust attaches to the digest, and `mutateDigest` pins the verified one. | Indirectly |
| A known-vulnerable image is built and signed by the real pipeline | Scan attestation condition at admission | Yes, the signed vulnerable image |
| Image pulled from a public registry | Registry allowlist | Yes, nginx |
| Image built from a fork, a feature branch or another workflow | Certificate identity pins workflow file and `refs/heads/main`; provenance pins the source repository and branch | No (covered by the policy, not exercised) |
| Build job forges provenance | Provenance comes from the isolated SLSA generator, with its own identity | No |
| Signed image hidden in an init or ephemeral container | Registry rule covers all three container lists; `verifyImages` checks every container | Offline policy tests |

## Out of scope

- **A malicious commit merged to `main`.** The pipeline will faithfully build and sign it. Branch protection and code review are the control there.
- **A compromised dependency with no known CVE.** The SBOM makes it findable after disclosure; nothing here detects it beforehand.
- **CVEs published after the build.** The attested scan is a snapshot. See "Rescanning" in [decisions](decisions.md).
- **Cluster administrators.** Someone who can edit or delete the Kyverno policies, or the webhook configuration, can turn the gate off.
- **Kyverno unavailable.** The chart's default webhook failure policy decides whether pods are refused or admitted while Kyverno is down. Production should run several replicas and choose `Fail`.
