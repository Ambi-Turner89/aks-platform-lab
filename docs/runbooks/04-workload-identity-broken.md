# 04: App can't read Key Vault (workload identity)
**Break it:** rename the service account in `deployment.yaml` only (not the federated credential).

**Symptom:** pods stuck `ContainerCreating`; event `FailedMount ... AADSTS70021: No matching federated identity record found`.

**Triage checklist (in order)**
1. SA has annotation `azure.workload.identity/client-id`? (`k.sh get sa -n demo -o yaml`)
2. Pod has label `azure.workload.identity/use: "true"`?
3. Federated credential subject == `system:serviceaccount:<ns>:<sa>` exactly?
4. Issuer == cluster OIDC issuer URL? (changes if the cluster is recreated; Terraform handles it)
5. Identity has `Key Vault Secrets User`? Key Vault reachable via private endpoint (DNS resolves to 10.20.5.x)?

**Fix:** align the SA name. **Prevent:** SA name comes from one place (tenant `service_account` input).
