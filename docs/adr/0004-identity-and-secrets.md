# ADR-0004: Identity and secrets: no credentials anywhere
**Status:** Accepted

| Actor | Mechanism |
|---|---|
| Humans | Entra ID groups → Azure RBAC on cluster / namespace scope; local accounts disabled |
| CI | GitHub OIDC → three user-assigned identities (plan: read-only · apply: env-gated · push: AcrPush only) |
| Workloads | Workload Identity: federated credential bound to `system:serviceaccount:<ns>:<sa>` |
| Kubelet | AcrPull on the platform ACR |

Secrets live in Key Vault (RBAC mode, private endpoint) and are mounted by the CSI driver with rotation. Secret **values** are written by admins out-of-band, never through Terraform, so they never land in state.
