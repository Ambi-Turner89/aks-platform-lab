# 06: Flux reconcile fails: admission denied
**Symptom:** `k.sh get kustomizations -n flux-system` shows `tenants` False; message contains `admission webhook "validation.gatekeeper.sh" denied`.

**Triage:** the message names the constraint (e.g. allowed images, `runAsNonRoot`).
```bash
./scripts/k.sh get constraints
```
**Fix:** fix the manifest (use the ACR image, add securityContext). Never "fix" by adding the namespace to `policy_excluded_namespaces`; that list is for Microsoft-managed system namespaces only and changes need platform review.
