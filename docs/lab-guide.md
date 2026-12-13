# Lab guide

Each module is 30–90 minutes. Every module ends with **"Say it in an interview"**: the one-line story to tell afterwards.
Before each session: `./scripts/start.sh` (if stopped). After: `./scripts/stop.sh` or `./scripts/down.sh`.

---

## Module 1: Read the platform before you touch it
Walk the repo in this order: `envs/lab/main.tf` → `modules/hub` → `modules/aks-spoke` → `modules/tenant` → `gitops/`.
Draw the hub-spoke picture yourself, then compare it with the diagram in the README.
- Why is the AKS private DNS zone in the **hub** and not the cluster's own resource group? (ADR-0003)
- Why does Terraform never talk to the Kubernetes API? (ADR-0002)

**Say it:** "Terraform owns Azure; Flux owns what runs in the cluster. That split is why the cluster can be fully private and CI never needs network access to it."

## Module 2: Prove it's not open to the world
```bash
az aks show -g <rg> -n <aks> --query "{private:apiServerAccessProfile.enablePrivateCluster, fqdn:privateFqdn, localAccounts:disableLocalAccounts}"
nslookup <privateFqdn>                      # from your laptop: no public answer
./scripts/k.sh get nodes                    # works: Entra auth + command invoke, and it's audited
az aks get-credentials -g <rg> -n <aks> --admin   # fails: no local admin
```
In the Portal, open the Key Vault → Networking. You'll see a private endpoint and a firewall that only allows your IP. Open the NSGs and check that inbound internet is denied.
Then check the audit trail: Log Analytics → `AKSAuditAdmin | take 20`. Your command invoke calls are there.

**Say it:** "No public API endpoint, no public ingress, no static credentials. Every admin action goes through Entra and lands in the audit log."

## Module 3: Pipelines and the change process
1. Create a branch, change `spot_max_count` to 3 in `envs/lab/variables.tf`, and open a PR.
2. Watch `terraform-pr`: fmt → tflint → **Trivy IaC scan** → plan posted as a comment. The first run will likely fail on accepted lab shortcuts. Triage each finding: fix it, or ignore it in `.trivyignore` with a written reason. That triage is the skill.
3. Merge it. `terraform-apply` waits for **your approval** in the `lab` environment.
4. Look at the identities in Azure: `id-github-plan` is Reader only, `id-github-apply` can write but only from the `lab` environment. Neither has a secret.

**Say it:** "Plan and apply use different OIDC identities. Pull requests can never change Azure, and applies need a human approval."

## Module 4: Drift detection
1. In the Portal, add a tag to the AKS cluster by hand ("clickops").
2. Actions → `drift-detection` → Run workflow. An issue opens with the diff.
3. Fix it either way: revert by re-running apply, or codify the change in a PR. See runbook 05.

**Say it:** "Nightly drift detection turns clickops into a ticket instead of a surprise during the next apply."

## Module 4b: Clickops vs code (a "temporary" NSG rule)
Goal: feel why Terraform shops avoid hand changes, and practise the break-glass → reconcile loop.

1. **Do it the old way.** Add a "temporary" rule by hand (harmless: allows a documentation-only IP):
   ```bash
   az network nsg rule create -g rg-akslab-centralus --nsg-name nsg-akslab-centralus-ingress \
     -n TEMP-debug --priority 3000 --access Allow --protocol Tcp --direction Inbound \
     --source-address-prefixes 203.0.113.10/32 --destination-port-ranges 8080
   ```
2. **Get caught.** Actions → `drift-detection` → Run workflow. An issue opens showing Terraform wants to *delete* `TEMP-debug`.
3. **See the danger.** Run `terraform-apply` (any unrelated change would do this). The rule silently disappears. Imagine the app team was mid-debug.
4. **Do it properly.** In a PR, add a `temporary_nsg_rules` variable to `modules/aks-spoke` and a `dynamic "security_rule"` block that renders it (each rule with a `ticket` and `expires` note). Add the same rule via `LAB_TFVARS`. Review the plan (exactly 1 rule added), merge, approve.
5. **Remove it properly.** A second PR empties the list. Drift check is clean.
6. **Discuss:** inline `security_rule` blocks (Terraform owns the *whole* rule list, so hand-added rules get removed) vs separate `azurerm_network_security_rule` resources (Terraform ignores rules it doesn't manage, so drift goes unnoticed). Which would you choose, and why?

**Say it:** "Changes go through code by default. In an emergency I'll make a break-glass change, then codify or revert it the same day, and drift detection proves we're back in sync."

## Module 5: Secure image supply chain
1. Edit `app/main.go`, push to main, and watch `app-build`: build → **Trivy scan** → SBOM → push with the OIDC push identity → **deploy PR**.
2. Break it on purpose: change the Dockerfile base to an old image (e.g. `golang:1.16` in the final stage). The scan should fail and nothing gets pushed.
3. Flip policy to enforcement: set `policy_effect = "Deny"` in `LAB_TFVARS` and apply. Then try to run a Docker Hub image:
   `./scripts/k.sh run nginx -n demo --image=nginx` should be denied by Azure Policy.

**Say it:** "The only path to production is build, scan, then ACR. Admission policy rejects anything else, so scanning can't be bypassed."

## Module 6: Workload identity and secrets
1. Trace the chain: `modules/tenant` (identity + federated credential) → `gitops/tenants/demo/namespace.yaml` (SA annotation) → `secret-provider.yaml`.
2. Rotate: `./scripts/seed-secret.sh "rotated at $(date)"`. Within about 2 minutes, `./scripts/smoke-test.sh` shows the new value.
3. Break it: change the SA name in `deployment.yaml` via PR. Pods fail to mount and the events say why. Revert. See runbook 04.

**Say it:** "Apps get Azure access through a federated credential bound to one service account in one namespace. There are no secrets to leak or rotate."

## Module 7: Self-service tenant onboarding
Follow `gitops/tenants/_template/README.md` to onboard a second team (`payments`), all in **one PR**.
Check what they got: a namespace, quotas, default-deny networking, their own identity, and access to only their namespace.
```bash
./scripts/k.sh get resourcequota,networkpolicy -n payments
```
**Say it:** "Onboarding is a pull request, not a ticket. Teams get a paved road with guardrails they can't remove."

## Module 8: Hub-spoke egress control (Firewall on, about 1–2 hours, ~$1)
1. Set `enable_firewall = true` and apply. The spoke now forces `0.0.0.0/0` to the hub firewall (UDR), and the cluster outbound type becomes `userDefinedRouting`. Read the plan carefully: this may **recreate the cluster**. When it's back, Flux redeploys everything from git with no manual steps.
2. Test egress: anything not on the allow-list is blocked.
   `./scripts/k.sh run t -n ingress --rm -i --restart=Never --image=mcr.microsoft.com/azure-cli -- curl -m 5 https://example.com` should time out.
   Logs: `AZFWApplicationRule | where Action == "Deny" | take 20`
3. Ingress through the firewall: browse to `http://<firewall_public_ip>/`. Only your IP is DNAT'ed to the internal gateway.
4. Run runbook 01 (firewall blocks image pulls).
5. **Turn it off:** `enable_firewall = false`, then apply.

**Say it:** "Spokes have no direct internet. Egress is allow-listed at the hub firewall and logged, and inbound arrives only through DNAT to an internal load balancer."

## Module 9: Resilience, SLOs and upgrades
1. Read `docs/slo.md`. Scale `demo-api` down to 0 via PR and watch the `TenantDeploymentDegraded` alert email arrive.
2. Spot: apply a burst deployment pinned to spot (runbook 03) and watch nodes scale up from 0 and back down.
3. Upgrade: set `kubernetes_version` one minor version behind in a fresh build, then upgrade. Watch the PDB keep the app available. Then make the PDB `minAvailable: 2` with 2 replicas and see the upgrade stall (runbook 02).
4. DR drill: `docs/dr.md`.

**Say it:** "I defined SLOs and alerts first. Then I proved recovery by rebuilding the whole platform from code in another region, with RTO measured in minutes."

## Module 10: Write the strategy
Read `docs/roadmap.md` and the ADRs. Then write **ADR-0007** yourself: pick one item from the roadmap (e.g. Defender for Containers or a per-tenant Key Vault) and argue for or against it with costs. That's the "set the strategy" muscle.
