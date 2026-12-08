# ADR-0003: Hub-spoke networking, central DNS, controlled egress
**Status:** Accepted

**Decision:**
- Hub owns shared services: firewall, private DNS zones, Log Analytics. Each cluster lives in its own spoke VNet, peered to the hub.
- Private DNS zones (AKS API, Key Vault) live **centrally in the hub** and are linked to each spoke. One place to resolve private endpoints; no zone sprawl.
- Azure CNI **Overlay** + Cilium: pods don't consume VNet IPs, so spokes stay small and address planning stays simple.
- Egress: UDR `0.0.0.0/0` → hub Azure Firewall with an FQDN allow-list (`outbound_type = userDefinedRouting`). Ingress: internal LB only; external exposure only via firewall DNAT.
- Lab: the firewall is a toggle because of cost; the address plan and routing are identical either way.

**Address plan:** hub 10.0.0.0/22 · spoke 10.20.0.0/16 (nodes /22, ingress /24, private endpoints /24) · pods 192.168.0.0/16 · services 172.16.0.0/16.
