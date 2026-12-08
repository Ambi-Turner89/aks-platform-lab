# 01: Pods stuck in ImagePullBackOff after enabling the firewall
**Break it:** with `enable_firewall = true`, remove `*.blob.core.windows.net` from `firewall_allowed_fqdns`, apply, then delete a demo pod.

**Symptom:** new pods are `ImagePullBackOff`; existing pods are fine.

**Triage**
```bash
./scripts/k.sh get pods -n demo
./scripts/k.sh describe pod <pod> -n demo        # "dial tcp ... i/o timeout" to *.blob.core.windows.net
```
```kusto
AZFWApplicationRule | where TimeGenerated > ago(30m) and Action == "Deny" | summarize count() by Fqdn
```
**Fix:** add the FQDN back via PR, then apply. ACR Basic serves layers from blob storage, which is why the registry FQDN alone isn't enough.

**Prevent:** keep the allow-list in code next to its source doc; make the firewall deny log a standing dashboard.
