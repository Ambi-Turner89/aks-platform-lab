# 02: Node upgrade hangs
**Break it:** set `minAvailable: 2` in the demo PDB (with 2 replicas), then trigger a node image upgrade:
`az aks nodepool upgrade -g <rg> --cluster-name <aks> -n system --node-image-only`

**Symptom:** upgrade sits in "Upgrading"; a node is cordoned but never drains.

**Triage**
```bash
./scripts/k.sh get pdb -A          # ALLOWED DISRUPTIONS = 0
./scripts/k.sh get events -A --field-selector reason=FailedEviction
```
**Fix:** set `minAvailable: 1` (or `maxUnavailable: 1`) via PR. The drain continues automatically.

**Prevent:** policy/CI check that a PDB never makes disruptions impossible; replicas > minAvailable.
