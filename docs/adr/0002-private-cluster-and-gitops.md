# ADR-0002: Private cluster with GitOps delivery
**Status:** Accepted

**Context:** A public API server, even with authorized IPs, is internet attack surface. Push-based CD from GitHub-hosted runners requires network access to the API.

**Decision:**
- Private cluster, no public FQDN. Terraform manages only Azure Resource Manager resources, never Kubernetes objects.
- Flux (AKS extension) **pulls** desired state from git. Terraform passes values (identity client IDs, vault name) to Flux through post-build substitution.
- Humans use `az aks command invoke` (Entra-authenticated, audited) through a custom least-privilege role. PROD alternative: self-hosted runners/jumpbox in the hub, or VPN.

**Consequences:** No inbound path to the control plane. Interactive debugging is a bit slower. GitOps also makes DR a rebuild instead of a restore.
