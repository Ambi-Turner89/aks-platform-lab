# ADR-0001: Terraform layout, state and versioning
**Status:** Accepted

**Context:** The platform must be reproducible, reviewable, and safe for several engineers to change.

**Decision:**
- Composable modules (`hub`, `aks-spoke`, `tenant`) consumed by thin environment roots (`envs/<env>`).
- Semantic versioning per module (CHANGELOG + `module/vX.Y.Z` git tags). Environments pin versions, so a module change rolls out env by env.
- Remote state in Azure Storage: Entra-only (shared keys disabled), GRS, blob versioning, soft delete, one state file per environment. Locking via blob lease.
- Bootstrap (state + CI identities) is a separate root with local state: it's the foundation everything else stands on.
- Nightly `plan -detailed-exitcode` for drift.

**Consequences:** More files than a single root. In exchange: small blast radius, independent upgrades, auditable history.
