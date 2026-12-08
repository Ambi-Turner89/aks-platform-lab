# Onboard a new team (self-service)

1. Copy this folder to `gitops/tenants/<teamname>/` and replace every `TEAMNAME` (lowercase letters/numbers).
2. Put your manifests in `app/` (start from `../demo/app`). Rules the platform enforces:
   - images must come from the platform ACR (built + scanned by CI)
   - pods run non-root, read-only root FS, no privilege escalation (restricted pod security)
   - expose through the shared Gateway with an `HTTPRoute`; label pods `platform.lab/expose: "true"`
   - no `LoadBalancer` services (quota = 0)
3. Add `- <teamname>` to `gitops/tenants/kustomization.yaml`.
4. Add your tenant to `tenants` in `envs/lab/terraform.tfvars` / the `TF_VAR_tenants` repo variable:
   `<teamname> = { service_account = "<teamname>-app", team_group_object_id = "<entra group id>" }`
5. Open one PR. CI posts the Terraform plan; the platform team reviews and merges.

You get: namespace, quotas, default-deny network policy, a workload identity that can read Key Vault
secrets, and write access to your namespace only for your Entra group.
