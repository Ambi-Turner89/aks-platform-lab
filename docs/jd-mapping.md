# Job description → this lab → your talking point

| JD line | What you built | Talking point |
|---|---|---|
| Strategy & roadmap across CI/CD, IaC, containers, observability, security | `docs/roadmap.md`, ADRs 0001–0006, Module 10 | "I write decisions down as ADRs with trade-offs and costs, then sequence them into a roadmap from lab-grade to production-grade." |
| Lead cross-team initiatives through adoption | Tenant onboarding template, CODEOWNERS, PR template | "Adoption comes from making the right path the easy path: onboarding is one PR with guardrails built in." |
| Own a large Terraform estate: modules, versioning, state, drift | `modules/*` with CHANGELOGs + tag refs, `bootstrap` remote state, `drift-detection.yml` | "Composable modules versioned with semver tags, remote state with Entra auth and versioning, and nightly drift detection that opens issues." |
| Security as code: identity, secrets, access policies, image scanning | Private AKS, OIDC CI, workload identity, Key Vault PE, Azure Policy deny, Trivy + SBOM | "No credential exists anywhere in the system: OIDC for CI, workload identity for apps, Entra for humans. Policy enforces that only scanned images run." |
| Resilience: multi-region, backup/DR, monitoring, SLOs | `docs/slo.md`, Prometheus alert rules, `docs/dr.md` region rebuild drill | "Clusters are cattle: the whole platform rebuilds from git into another region. I measured the RTO, and stateful data gets Azure Backup / geo-replication." |
| Reusable templates & AKS patterns, self-service | `modules/tenant`, `gitops/tenants/base` + `_template` | "A golden path: namespace, quota, default-deny, identity, scoped RBAC, all from a template." |
| Final escalation point; clean up tech debt | `docs/runbooks/*` drills, "Known lab gaps", roadmap debt list | "I practise failure on purpose: firewall drops, PDB-blocked upgrades, broken federation. Then I write the runbook." |
| Mentor, raise standards through influence | ADRs, runbooks, PR template, this repo | "The repo is the teaching tool. Standards live in templates and CI checks, not in my head." |

## Interview prep: questions this lab lets you answer from experience
- Walk me through hub-and-spoke for AKS. Where does DNS live and why?
- How does a private cluster get deployed to from CI? *(GitOps pull + ARM-only Terraform + command invoke for break-glass)*
- How do pods authenticate to Azure without secrets?
- How do you stop someone deploying an unscanned image?
- What happens to egress when you put a firewall in front of AKS? What breaks first?
- How do you detect and handle Terraform drift?
- How would you take this to multi-region active/passive?
