resource "azurerm_resource_group" "spoke" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = var.tags
}

resource "azurerm_virtual_network" "spoke" {
  name                = "vnet-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.spoke.name
  address_space       = [var.address_space]
  tags                = var.tags
}

# Overlay CNI: pods use 192.168.0.0/16 (not VNet IPs), so subnets stay small.
resource "azurerm_subnet" "nodes" {
  name                 = "snet-aks-nodes"
  resource_group_name  = azurerm_resource_group.spoke.name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [cidrsubnet(var.address_space, 6, 0)] # 10.20.0.0/22
}

resource "azurerm_subnet" "ingress" {
  name                 = "snet-ingress"
  resource_group_name  = azurerm_resource_group.spoke.name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [cidrsubnet(var.address_space, 8, 4)] # 10.20.4.0/24
}

resource "azurerm_subnet" "private_endpoints" {
  name                              = "snet-private-endpoints"
  resource_group_name               = azurerm_resource_group.spoke.name
  virtual_network_name              = azurerm_virtual_network.spoke.name
  address_prefixes                  = [cidrsubnet(var.address_space, 8, 5)] # 10.20.5.0/24
  private_endpoint_network_policies = "Enabled"
}

# ---------- NSGs: nothing inbound from the internet, anywhere ----------
resource "azurerm_network_security_group" "spoke" {
  for_each            = toset(["nodes", "ingress", "pe"])
  name                = "nsg-${var.name}-${each.key}"
  location            = var.location
  resource_group_name = azurerm_resource_group.spoke.name
  tags                = var.tags

  security_rule {
    name                       = "deny-internet-inbound"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "nodes" {
  subnet_id                 = azurerm_subnet.nodes.id
  network_security_group_id = azurerm_network_security_group.spoke["nodes"].id
}

resource "azurerm_subnet_network_security_group_association" "ingress" {
  subnet_id                 = azurerm_subnet.ingress.id
  network_security_group_id = azurerm_network_security_group.spoke["ingress"].id
}

resource "azurerm_subnet_network_security_group_association" "pe" {
  subnet_id                 = azurerm_subnet.private_endpoints.id
  network_security_group_id = azurerm_network_security_group.spoke["pe"].id
}

# ---------- Hub <-> spoke peering ----------
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                      = "peer-to-hub"
  resource_group_name       = azurerm_resource_group.spoke.name
  virtual_network_name      = azurerm_virtual_network.spoke.name
  remote_virtual_network_id = var.hub.vnet_id
  allow_forwarded_traffic   = true
}

resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  name                      = "peer-to-${var.name}"
  resource_group_name       = var.hub.resource_group_name
  virtual_network_name      = var.hub.vnet_name
  remote_virtual_network_id = azurerm_virtual_network.spoke.id
  allow_forwarded_traffic   = true
}

# Spoke resolves the hub's central private DNS zones.
resource "azurerm_private_dns_zone_virtual_network_link" "spoke" {
  for_each              = var.hub.private_dns_zone_ids
  name                  = "link-${var.name}"
  resource_group_name   = var.hub.resource_group_name
  private_dns_zone_name = element(split("/", each.value), length(split("/", each.value)) - 1)
  virtual_network_id    = azurerm_virtual_network.spoke.id
  tags                  = var.tags
}

# ---------- Forced tunnelling to the hub firewall ----------
resource "azurerm_route_table" "egress" {
  count                         = var.egress_via_firewall ? 1 : 0
  name                          = "rt-${var.name}-egress"
  location                      = var.location
  resource_group_name           = azurerm_resource_group.spoke.name
  bgp_route_propagation_enabled = false
  tags                          = var.tags

  route {
    name                   = "default-to-firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = var.hub.firewall_private_ip
  }
}

resource "azurerm_subnet_route_table_association" "nodes" {
  count          = var.egress_via_firewall ? 1 : 0
  subnet_id      = azurerm_subnet.nodes.id
  route_table_id = azurerm_route_table.egress[0].id
}
