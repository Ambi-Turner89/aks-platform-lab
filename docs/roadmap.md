# Platform roadmap (lab → production)

## Now (this lab)
Private AKS, hub-spoke, OIDC CI, GitOps, policy, image scanning, SLO alerts, drift detection.

## Next: harden (low cost)
- ABAC condition on the apply identity: it may only assign AcrPull/AcrPush/Key Vault Secrets User/AKS RBAC roles
- Request-based SLOs at the gateway + burn-rate alerts
- Pin GitHub Actions to commit SHAs; Dependabot already proposes updates
- Image signing (Notation) + policy to verify signatures
- Release module tags (`hub/v1.0.0`...) and switch `envs/lab` to tag refs

## Later: production-grade (cost decisions; write ADRs)
| Item | Why | Rough cost |
|---|---|---|
| AKS Standard tier + 3 zonal system nodes | Uptime SLA, zone resilience | +$75/mo tier + nodes |
| ACR Premium + private endpoint + geo-replication | Close the last public data path; DR | ~+$45/mo |
| Firewall always on (Standard for IDPS/TLS inspection) | Egress control 24/7 | $290–900/mo |
| Defender for Containers | Runtime threat detection, registry scanning | ~$7/vCore/mo |
| Per-tenant Key Vaults | Blast-radius isolation | small |
| Azure Backup for AKS | Stateful workloads | per-namespace + storage |
| Second region active/passive + Front Door | Multi-region failover | ~2× + Front Door |
| AMPLS (Azure Monitor Private Link) | Monitoring over private network | small |

## Tech debt register
| Debt | Impact | Fix |
|---|---|---|
| Gateway API enabled by CLI (`post-apply.sh`), not azurerm | A Terraform update could drift it | Move to azurerm/azapi when supported |
| One shared Key Vault | Tenants could read each other's secrets if roles were mis-scoped | Vault per tenant |
| Modules referenced by local path | No independent versioning yet | Tag + git refs |
