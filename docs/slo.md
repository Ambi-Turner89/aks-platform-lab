# Service level objectives (demo-api)

| SLI | Measured by | SLO (30-day) | Alert |
|---|---|---|---|
| Availability: desired replicas available | kube-state-metrics `kube_deployment_status_replicas_available / spec_replicas` | 99.5% of minutes | `TenantDeploymentDegraded` (5 min) |
| Stability: no crash loops | `kube_pod_container_status_restarts_total` | < 3 restarts / 15 min | `PodCrashLooping` |
| Platform: nodes Ready | `kube_node_status_condition` | 99.9% | `NodeNotReady` (sev 1) |

**Error budget:** 0.5% of 30 days ≈ 3.6 hours. If it's burned, pause risky changes (upgrades, policy flips) until the next window.

**Why these, and what's next:** they're cheap and work with default Managed Prometheus scraping. The next step is a *request-based* SLI (success rate and latency at the gateway) by enabling Envoy metrics scraping on the `ingress` namespace, plus multi-window burn-rate alerts. That's on the roadmap.

**Lab reality:** a single system node and the Free tier can't meet 99.5%, and that's fine. The point is the mechanism: define the SLI, alert on it, and spend the budget consciously.
