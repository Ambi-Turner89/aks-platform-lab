# Setup from scratch (personal computer + GitHub account)

Plan on about 60–90 minutes the first time. Most of that is waiting on Azure. Do the steps in order.

> **Windows users:** run every command in **Git Bash** (installed with Git in step 1), not PowerShell or CMD. The `scripts/` are bash scripts.

---

## 1. Install the tools

You need five tools: **Git**, **Azure CLI**, **Terraform**, **VS Code** (an editor) and optionally **GitHub Desktop**.
You do **not** need kubectl or Docker on your machine. The cluster is private, so `kubectl` runs inside Azure through `scripts/k.sh`, and images are built by GitHub Actions.

### Windows (PowerShell, run once as your normal user)
```powershell
winget install --id Git.Git -e
winget install --id Microsoft.AzureCLI -e
winget install --id Hashicorp.Terraform -e
winget install --id Microsoft.VisualStudioCode -e
winget install --id GitHub.GitHubDesktop -e      # optional, easiest way to push files
```
Close every terminal, then open **Git Bash** from the Start menu.

### Mac (Terminal)
Install Homebrew first if you don't have it (https://brew.sh), then:
```bash
brew install git azure-cli terraform
brew install --cask visual-studio-code github   # 'github' = GitHub Desktop (optional)
```
On a Mac, `brew install terraform` may say it moved to a tap. If it does, run `brew tap hashicorp/tap && brew install hashicorp/tap/terraform`.

### Check everything works
```bash
git --version
az version
terraform -version      # 1.6 or newer
```

Optional VS Code extensions: **HashiCorp Terraform** and **YAML** (Red Hat).

---

## 2. Put the code in a GitHub repo

**Public or private?** Use **public** if you're comfortable with it. Flux (running in the cluster) pulls the `gitops/` folder from this repo, and a public repo needs no credentials. Nothing secret lives in the repo by design, and your IDs go in GitHub *variables*, which only collaborators can see. A public repo also works as a portfolio piece. A private repo works too, but needs one extra step (see "Private repo" at the bottom).

1. On github.com, click **New repository**, name it `aks-platform-lab`, and tick **nothing** (no README, no .gitignore).
2. Unzip `aks-platform-lab.zip` somewhere easy, e.g. `Documents/aks-platform-lab`.

**Option A: GitHub Desktop (easiest)**
File → Add local repository → pick the unzipped folder → it offers to "create a repository" → yes → **Publish repository**, using the same name. Untick "Keep this code private" if you chose public.

**Option B: command line**
```bash
cd ~/Documents/aks-platform-lab
git init -b main
git add .
git commit -m "Initial platform lab"
git remote add origin https://github.com/<you>/aks-platform-lab.git
git push -u origin main
```

**Avoid drag-and-drop on github.com.** It can silently skip the hidden `.github/` folder (which holds the pipelines), and Mac Finder hides it entirely. If you do use it, check afterwards that `.github/workflows/` shows up in the repo.

Then replace `@OWNER` in `.github/CODEOWNERS` with your GitHub username.

---

## 3. Sign in to Azure and prepare the subscription
```bash
az login                                    # opens a browser
az account list -o table                    # find your demo subscription
az account set --subscription "<sub id>"
SUB=$(az account show --query id -o tsv); echo $SUB
```

Register the resource providers the lab uses. This takes a few minutes and is safe to re-run.
```bash
for p in Microsoft.ContainerService Microsoft.KubernetesConfiguration Microsoft.Monitor \
         Microsoft.AlertsManagement Microsoft.Insights Microsoft.OperationalInsights \
         Microsoft.ManagedIdentity Microsoft.KeyVault Microsoft.ContainerRegistry Microsoft.Network; do
  az provider register --namespace $p
done
```

**Check your Spot quota.** Demo subscriptions often have 0. In the Portal, go to **Quotas → Compute**, pick your region (default `centralus`), and look for **Total Regional Spot vCPUs**. You need at least 4. Request an increase if needed. It's usually quick, and the lab works without Spot until it comes through.

**Create the admin group.** Humans get access through a group, never directly.
```bash
az ad group create --display-name aks-lab-admins --mail-nickname aks-lab-admins
GROUP_ID=$(az ad group show -g aks-lab-admins --query id -o tsv)
az ad group member add -g aks-lab-admins --member-id $(az ad signed-in-user show --query id -o tsv)
echo "admin_group_object_id = $GROUP_ID"
```
If your demo tenant won't let you create groups, ask the tenant admin, or create it in the Portal (Entra ID → Groups).

---

## 4. Bootstrap: state storage + GitHub identities (run once, from your laptop)
```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars: subscription_id and github_repo = "<you>/aks-platform-lab"
terraform init
terraform apply          # type 'yes'
terraform output         # keep this window open, you need these values next
```
This bootstrap state stays local in `bootstrap/terraform.tfstate`. It's small and git-ignored. Back it up (OneDrive/iCloud) or just re-import if you lose it.

---

## 5. Configure GitHub

**Environment (the approval gate).** Repo → **Settings → Environments → New environment** → name it `lab` → tick **Required reviewers** → add yourself → Save.

**Allow the pipeline to open deploy PRs.** Settings → **Actions → General** → Workflow permissions → tick **Allow GitHub Actions to create and approve pull requests** → Save.

**Protect main.** Settings → **Rules → Rulesets → New branch ruleset** → target `main` → require a pull request before merging, and block force pushes.

**Variables.** Settings → **Secrets and variables → Actions → Variables tab → New repository variable**. These are IDs, not secrets: OIDC means there are no passwords to store.

| Variable | Value |
|---|---|
| `AZURE_TENANT_ID` | bootstrap output `tenant_id` |
| `AZURE_SUBSCRIPTION_ID` | bootstrap output `subscription_id` |
| `AZURE_CLIENT_ID_PLAN` | bootstrap output `client_id_plan` |
| `AZURE_CLIENT_ID_APPLY` | bootstrap output `client_id_apply` |
| `AZURE_CLIENT_ID_PUSH` | bootstrap output `client_id_push` |
| `TFSTATE_RG` | `rg-tfstate` |
| `TFSTATE_ACCOUNT` | bootstrap output `state_storage_account` |
| `LAB_TFVARS` | the whole block below, multi-line |
| `ACR_LOGIN_SERVER` | set **after** the first apply (step 6) |

`LAB_TFVARS` (get your IP with `./scripts/my-ip.sh`):
```hcl
subscription_id       = "<sub id>"
owner                 = "stephen"
alert_email           = "<your email>"
admin_group_object_id = "<GROUP_ID from step 3>"
ci_push_principal_id  = "<bootstrap output push_principal_id>"
gitops_repo_url       = "https://github.com/<you>/aks-platform-lab"
admin_source_ip       = "<your public IP>"
enable_firewall       = false
policy_effect         = "Audit"
```

---

## 6. First deploy
1. Repo → **Actions** → `terraform-apply` → **Run workflow**. When it pauses, click **Review deployments → Approve**.
   It takes about 15–25 minutes, and the private cluster is the slow part.
2. Set up local access to the same state, so the scripts can read outputs:
   ```bash
   cd envs/lab
   cp backend.hcl.example backend.hcl        # fill storage_account_name
   cp terraform.tfvars.example terraform.tfvars   # same values as LAB_TFVARS
   terraform init -backend-config=backend.hcl
   terraform output
   ```
3. Add the `ACR_LOGIN_SERVER` repo variable from `terraform output -raw acr_login_server`.
4. Seed the secret, which is never stored in Terraform: `./scripts/seed-secret.sh`
5. Build the app: Actions → `app-build` → **Run workflow**. It builds, scans, pushes, and opens a **Deploy demo-api** PR. Merge it.
6. Wait about 2 minutes for Flux, then run `./scripts/smoke-test.sh`. You should see `secret=Hello from Key Vault...`

Now go to [lab-guide.md](lab-guide.md).

---

## Day to day
| Goal | Command |
|---|---|
| kubectl against the private cluster | `./scripts/k.sh get pods -A` |
| Pause (VMs off) | `./scripts/stop.sh` / `./scripts/start.sh` |
| Tear down (cheapest) | `./scripts/down.sh`, then rebuild with the `terraform-apply` workflow |
| Your IP changed | update `admin_source_ip` in `LAB_TFVARS` + local tfvars, re-apply |

## Private repo (optional)
Create a fine-grained GitHub token with **read-only Contents** on this repo, then store it *in the cluster*, not in Terraform:
```bash
./scripts/k.sh create secret generic flux-git-auth -n flux-system \
  --from-literal=username=git --from-literal=password=<token>
```
Then add `local_auth_reference = "flux-git-auth"` to the `git_repository` block in `envs/lab/main.tf`.

## Troubleshooting first runs
- **`AuthorizationFailed` in Actions:** role assignments take up to 5 minutes to propagate after bootstrap. Re-run.
- **OIDC "No matching federated identity record found for presented assertion subject 'repo:Owner@123/repo@456:...'":** GitHub now puts immutable owner/repo IDs in the token subject for newer repos. Copy the part between `repo:` and the next `:` from the error into `github_repo` in `bootstrap/terraform.tfvars` (e.g. `Owner@123/repo@456`) and re-apply bootstrap.
- **OIDC "no matching federated identity" (other):** `github_repo` in bootstrap must match `owner/repo` exactly (case-sensitive), and the apply job must use environment `lab`.
- **Key Vault 403 from your laptop:** your public IP changed. Update `admin_source_ip`.
- **Spot pool stuck at 0 with pending pods:** Spot quota is 0, or capacity is unavailable. Check the pending pod's events with `./scripts/k.sh describe pod ...`.
- **Bootstrap fails creating the container with 403:** your data-plane role is still propagating. Wait a minute and run `terraform apply` again.
- **First PR fails the Trivy IaC scan:** expected. Trivy flags the lab's accepted shortcuts (ACR Basic, purge protection off...). For each one, decide: fix it, or add the check ID to `.trivyignore` **with a comment saying why**. That's Module 3's real exercise.
- **Policy assignment error about a parameter name:** Microsoft occasionally renames built-in policy parameters. Check the definition in the Portal (Policy → Definitions) and match `policy.tf`.
- **`post-apply.sh` failed:** Gateway API flag names may have changed. See the link it prints.
