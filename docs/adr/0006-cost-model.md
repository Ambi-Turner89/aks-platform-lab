# ADR-0006: Cost model for non-production environments
**Status:** Accepted

- Free control plane tier, a single system node, Spot user pool from zero.
- Expensive shared services (firewall) are toggles. Environments are destroyed when idle and rebuilt from code (~20 min).
- Log cost controlled at the source: DCR filters tables and namespaces, 5-minute interval, daily ingestion cap. Only `kube-audit-admin` (writes), not full audit.
- Budgets with actual + forecast alerts on every resource group.
- Everything is tagged (`env`, `owner`, `managed_by`) for showback.
