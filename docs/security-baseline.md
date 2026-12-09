# Security baseline

Each control: what it is, where it's enforced in code, and how to verify it yourself.

| # | Control | Where | Verify |
|---|---|---|---|
| 1 | Private API server, no public FQDN | `aks-spoke/aks.tf` `private_cluster_*` | `az aks show ... --query apiServerAccessProfile` |
| 2 | Entra-only auth, local accounts disabled | `aks.tf` `local_account_disabled` | `az aks get-credentials --admin` fails |
| 3 | Azure RBAC for Kubernetes; humans via groups only | `identity.tf`, `tenant/main.tf` | `az role assignment list --scope <aks id>` shows groups only |
| 4 | Least-privilege break-glass (custom role: command invoke only) | `bootstrap/main.tf` (defined), `identity.tf` (assigned) | Role definition has 3 actions; pipeline cannot create roles |
| 5 | No inbound internet on any subnet | `network.tf` NSGs | Portal → NSG rules |
| 6 | Ingress via **internal** LB only; external only via firewall DNAT from admin IP | `gitops/platform/ingress.yaml`, `hub/firewall.tf` | `k.sh get svc -n ingress` → no public IP |
| 7 | Egress allow-list at hub firewall (when on), logged | `hub/firewall.tf`, `envs/lab/main.tf` | `AZFWApplicationRule \| where Action=="Deny"` |
| 8 | Key Vault: RBAC mode, private endpoint, firewall default-deny | `services.tf` | Portal → Networking |
| 9 | Secret values never in Terraform state or git | `scripts/seed-secret.sh` | `grep -r demo-message envs/` → only the name |
| 10 | Workload identity bound to one SA in one namespace | `tenant/main.tf` | federated credential `subject` |
| 11 | CI uses OIDC (no secrets); plan/apply/push split; apply gated by environment approval | `bootstrap/main.tf`, workflows | GitHub → Settings → Secrets: empty |
| 12 | Terraform state: Entra-only, GRS, versioned, soft delete | `bootstrap/main.tf` | Storage account → Configuration |
| 13 | IaC scanned on every PR (Trivy config, tflint) | `terraform-pr.yml` | PR checks |
| 14 | Images built from distroless, scanned (fail on fixable HIGH/CRITICAL), SBOM produced | `app/Dockerfile`, `app-build.yml` | workflow artifacts |
| 15 | Only images from platform ACR may run (Azure Policy) | `policy.tf` | Module 5 test |
| 16 | Restricted pod security (Policy + PSA labels) | `policy.tf`, tenant namespaces | non-root/privileged pod is rejected |
| 17 | Default-deny network policy per tenant (Cilium) | `gitops/tenants/base` | `k.sh get netpol -n demo` |
| 18 | Tenants can't create public load balancers | `quota.yaml` `services.loadbalancer: 0` | try it |
| 19 | Control-plane audit + Entra sign-in logs | `aks.tf` diagnostic setting | `AKSAuditAdmin` table |
| 20 | Automatic patching in a maintenance window; image cleaner | `aks.tf` | `az aks maintenanceconfiguration list` |
| 21 | Drift detection nightly | `drift-detection.yml` | Module 4 |
| 22 | Cost guardrails: budgets + log ingestion cap | `envs/lab/main.tf`, `hub/main.tf` | Cost Management → Budgets |

## Known lab gaps (accepted, documented)
- ACR Basic is reachable publicly (auth still required). PROD: Premium + private endpoint + `public_network_access_enabled = false`.
- Without the firewall, egress goes out through the AKS load balancer (no FQDN filtering). PROD: firewall always on, or NAT Gateway + Cilium FQDN policies.
- The apply identity can assign any role. PROD: ABAC-conditioned RBAC Administrator.
- No Defender for Containers (runtime threat detection). See roadmap.
