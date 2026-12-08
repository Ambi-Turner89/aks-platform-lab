# 03: Spot capacity and eviction
**Exercise:** apply a burst workload pinned to spot. Its image must come from ACR (allowed-images policy):
```bash
az acr import -n <acr_name> --source mcr.microsoft.com/oss/kubernetes/pause:3.6 --image tools/pause:3.6
```
Create `burst.yaml` with a Deployment (6 replicas, `requests.cpu: 500m`), a toleration for `kubernetes.azure.com/scalesetpriority=spot:NoSchedule`, a node affinity to that label, and the restricted securityContext. Then:
`./scripts/k.sh -f burst.yaml apply -f burst.yaml -n demo`

**Watch:** `./scripts/k.sh get nodes -w` shows spot nodes appear within minutes. Delete the deployment and they scale back to 0 after about 10 minutes.

**Simulate eviction:** `az vmss simulate-eviction` on a spot instance (node resource group). Pods reschedule; if the system node lacks room they go Pending until spot returns.

**Lesson:** spot is for interruptible work. Production needs an on-demand user pool for anything with an SLO.
