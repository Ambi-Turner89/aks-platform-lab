# aks-spoke module changelog
Semantic versioning. Tag releases as `aks-spoke/vX.Y.Z`. Breaking input changes = major bump.

## 1.0.0
- Spoke VNet peered to hub, NSGs, optional forced tunnelling via hub firewall
- Private AKS (central private DNS zone), Entra-only + Azure RBAC, workload identity
- Azure CNI Overlay + Cilium, Azure Linux, Spot user pool from 0
- ACR (AcrPull for kubelet, AcrPush for CI), Key Vault behind private endpoint
- Container Insights DCR, Managed Prometheus, SLO alert rules, control-plane audit logs
- Azure Policy: restricted pod security + allowed-images (Audit → Deny)
- Flux extension
