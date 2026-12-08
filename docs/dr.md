# DR drill: rebuild in another region

**Model:** the cluster is disposable; git and Azure are the sources of truth. Stateless workloads come back through Flux. Stateful data would use Azure Backup for AKS / database geo-replication (none in this lab, so it's called out in the ADR).

## Drill (about 1 hour, ~$1)
1. Note the time: **T0**.
2. Simulate losing the region: `./scripts/down.sh` (or just pretend `centralus` is gone).
3. In `LAB_TFVARS`, change `location = "eastus2"`. Use a new state key so both regions can coexist: re-init with `-backend-config="key=lab-eastus2.tfstate"` (or update the workflows' `key=`).
4. Run `terraform-apply`, then `post-apply`, then `seed-secret.sh`. Flux redeploys everything. Re-run `app-build` if the image needs to be in the new ACR (or use ACR geo-replication in prod).
5. `./scripts/smoke-test.sh` passes: **T1**. **RTO = T1 − T0.** Write it in this file.

## Findings to discuss (fill in after the drill)
- What was manual? (secret seeding, image rebuild, Gateway enablement)
- What would make it hands-off? (Premium ACR geo-replication, Key Vault in the paired region, Front Door in front of two regional gateways for active/passive)

| Date | From → to | RTO | Manual steps | Fixes raised |
|---|---|---|---|---|
| | | | | |
