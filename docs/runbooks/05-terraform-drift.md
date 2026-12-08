# 05: Drift detected
**Trigger:** the `drift-detection` workflow opened an issue.

1. Read the diff. Who changed it? Activity Log on the resource: `az monitor activity-log list --resource-id <id> --offset 2d`
2. Decide:
   - **Unwanted** (clickops, debugging leftover): re-run `terraform-apply` to revert. Talk to whoever did it.
   - **Wanted** (hotfix in an incident): codify it in a PR, so the next apply doesn't undo the fix.
   - **Expected noise** (Azure-managed field): add a scoped `lifecycle { ignore_changes }` with a comment explaining why.
3. Close the issue with a link to the PR or run.

**Prevent:** Azure Policy / RBAC so humans have Reader in non-break-glass situations.
