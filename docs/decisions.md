# Design decisions

| Decision | Reason | Cost |
| --- | --- | --- |
| Keyless signing (Fulcio + Rekor) | No private key to store, rotate or leak. The identity is the workflow file and branch, which is what the policy actually cares about. | Depends on the public Sigstore services, and signing events are public in Rekor. |
| Policy trusts `build-sign.yml@refs/heads/main`, not the repository | A workflow on a feature branch, or a different workflow file, cannot produce an admissible signature. | Moving or renaming the workflow means updating the policy in the same change. |
| Separate SLSA generator for provenance | The generator runs in its own reusable workflow, so the build job cannot write or edit the provenance. That isolation is what makes it SLSA Build Level 3. | The generator must be referenced by tag, not commit SHA, unlike every other action here. |
| Signed scan result, checked at admission | CI can be misconfigured or overridden; the cluster still sees the evidence. The demo's vulnerable image shows a valid signature is not enough. | The scan is as old as the build. New CVEs need a rebuild (see below). |
| Block fixable criticals only | A critical CVE with no fix gives the team nothing to do except stop shipping. The full report is attested, so the rule can be tightened without changing the pipeline. | Unfixed criticals reach production and need tracking elsewhere. |
| Same CVE rule in CI and in the cluster | An image that passes CI is never surprised at deploy time. | The rule exists twice (jq and JMESPath) and must be changed in both places. |
| Grype scans the image, Syft writes the SBOM | Grype's distro detection is most reliable on the image. Syft produces the SPDX document that is attested. | The image is read twice. |
| cosign 2.x, not 3.x | cosign 3 stores signatures as Sigstore bundles by default. Kyverno's `ClusterPolicy` `verifyImages` rule reads the `.sig` and `.att` tags that cosign 2 writes. | Pinned to an older major version. Moving to Kyverno `ImageValidatingPolicy` would remove this constraint. |
| Kyverno 1.19 (chart 3.9), not 1.20 | Kyverno 1.20 stopped executing legacy `kyverno.io` policy types, including the `ClusterPolicy` used here, and its CLI refuses to load them. 1.19 is the last release line that runs them. | Pinned below the current release until the policies move to `ImageValidatingPolicy` and `ValidatingPolicy`. |
| Kyverno rather than Sigstore policy-controller | One engine for supply-chain rules and ordinary policy, with a CLI for offline tests. | Kyverno is a larger install. |
| `mutateDigest: true` | The kubelet pulls exactly the digest that was verified, even if someone moves the tag afterwards. | Deployments show digests, not readable tags. |
| Opt-in namespaces | System components and add-ons keep working without exemptions. | A workload in an unlabelled namespace is not protected. Pair with a policy that requires the label in production. |
| Demo uses server-side dry run for refused images | The request goes through full admission, but a vulnerable image is never pulled or scheduled. | A dry run does not prove the kubelet would have pulled it; the admitted case uses a real rollout. |
| Actions pinned by commit SHA | Tags can be moved, as the 2025 `tj-actions/changed-files` compromise showed. | Updates come through Dependabot pull requests. |

## Not done yet

- **Rescanning.** A scheduled job that rescans the current release and attests a new report, plus a policy rule that rejects scan results older than a set age.
- **Kyverno `ImageValidatingPolicy`.** The CEL-based successor to `verifyImages`, which reads cosign 3 bundles. Migrating the two policies (with `ValidatingPolicy` for the registry rule) is also what allows moving to Kyverno 1.20 and later.
- **Requiring the namespace label.** A policy that refuses unlabelled namespaces outside an allowlist.
