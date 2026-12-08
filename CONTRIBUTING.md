# Contributing

## Flow
branch → PR (CI: fmt, tflint, Trivy, plan comment) → review → merge → `terraform-apply` waits for approval in env `lab`.

## Modules
- Change a module = update its `CHANGELOG.md` and bump the version (semver: breaking input/output change = major).
- After merge, tag it: `git tag aks-spoke/v1.1.0 && git push --tags`.
- Environments reference tags (`?ref=aks-spoke/v1.1.0`) once released. Upgrade envs one at a time.

## Rules
- No secrets in git, tfvars, or Terraform-managed values.
- Every lab-only shortcut gets a `PROD:` comment.
- New platform decision = new ADR in `docs/adr/`.
