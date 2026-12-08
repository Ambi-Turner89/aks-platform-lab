# AKS Platform Lab

A small, production-shaped Azure Kubernetes platform, built with Terraform, GitHub Actions and Flux. It's secure by default: **no public API endpoint, no public ingress, no secrets in code or pipelines**. It's sized for a demo subscription and fully rebuildable from git.

> **Start here:** [docs/setup.md](docs/setup.md) (install + first deploy) → [docs/lab-guide.md](docs/lab-guide.md) (10 hands-on modules)

## Architecture

```mermaid
flowchart LR
  subgraph GH[GitHub]
    PR[PR: fmt · tflint · Trivy · plan] --> APPLY[apply<br/>env 'lab' approval]
    APP[app-build: build · Trivy · SBOM] --> DPR[deploy PR]
    DRIFT[nightly drift check] --> ISSUE[issue]
  end
  subgraph AZ[Azure subscription]
    subgraph HUB[Hub VNet]
      FW[Azure Firewall Basic<br/>optional]
      DNS[(Private DNS zones)]
      LAW[(Log Analytics)]
    end
    subgraph SPOKE[Spoke VNet]
      AKS[Private AKS<br/>Entra RBAC · Cilium · Workload ID]
      GW[Internal Gateway<br/>10.20.4.10]
      KV[Key Vault<br/>private endpoint]
    end
    ACR[(ACR)]
    STATE[(TF state<br/>no shared keys)]
  end
  APPLY -- OIDC --> AZ
  APP -- OIDC push --> ACR
  AKS -- Flux pulls gitops/ --> GH
  SPOKE <-- peering --> HUB
  SPOKE -. 0.0.0.0/0 when FW on .-> FW
  FW -- DNAT admin IP only --> GW
  AKS --> KV
  AKS --> ACR
```

## Repo layout
| Path | What |
|---|---|
| `bootstrap/` | One-time: state storage + three GitHub OIDC identities (plan / apply / push) |
| `modules/hub` | Hub VNet, optional Firewall, central private DNS, shared Log Analytics |
| `modules/aks-spoke` | Spoke network, private AKS, ACR, Key Vault, monitoring, alerts, Azure Policy, Flux |
| `modules/tenant` | Self-service onboarding (Azure side): workload identity, Key Vault access, namespace-scoped RBAC |
| `envs/lab` | The environment root module that wires the modules together |
| `gitops/` | What Flux applies: shared ingress, tenant guardrails, the demo app |
| `app/` | Tiny Go service used to exercise the supply chain |
| `.github/workflows` | terraform-pr, terraform-apply, drift-detection, app-build |
| `docs/` | Setup, lab guide, ADRs, security baseline, SLOs, DR, runbooks, roadmap |

## Security at a glance
See [docs/security-baseline.md](docs/security-baseline.md) for every control, where it lives in code, and how to verify it.

## Cost (rough, pay-as-you-go, US region; check the Azure pricing calculator)
| State | ~Monthly |
|---|---|
| Running 24/7 | ~$110–130 |
| Stopped (`stop.sh`) | ~$40–50 (LB, IPs, private endpoint, disks, ACR, logs) |
| Destroyed (`down.sh`) | ~$1 (state storage) |
| **Firewall left on** | **+~$290**. Only turn it on for Module 8. |

Budgets on both resource groups email you at 50% (actual) and 100% (forecast).

## Lab vs production
Every shortcut is commented in code with `PROD:`. The main ones: Free control plane tier, 1 system node with no zones, ACR Basic (no private endpoint), Key Vault purge protection off, one shared vault, and a single region. [docs/roadmap.md](docs/roadmap.md) lists what changes for production and why.
