# ADR-0005: Container image supply chain
**Status:** Accepted

1. Build in CI from a minimal base (distroless, non-root).
2. Trivy scan: fail on fixable HIGH/CRITICAL. CycloneDX SBOM stored with the run.
3. Push to ACR with the push identity only (OIDC). Tag = git SHA (immutable, traceable).
4. Release = merging an auto-generated deploy PR that bumps the tag in `gitops/`.
5. Admission: Azure Policy allows only images matching the platform ACR, plus restricted pod security.

**Lab gap:** ACR Basic has no private endpoint or network rules. Compensating controls: no admin user, no anonymous pull, scoped push identity, admission allow-list. PROD: Premium + private endpoint + Defender scanning + signature verification.
