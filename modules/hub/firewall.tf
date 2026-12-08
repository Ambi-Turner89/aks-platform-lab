# Azure Firewall Basic: all spoke egress is forced through here (UDR in the spoke).
# Default-deny: anything not in the allow-list below is dropped and logged.

resource "azurerm_public_ip" "fw" {
  count               = var.enable_firewall ? 1 : 0
  name                = "pip-${var.name}-fw"
  location            = var.location
  resource_group_name = azurerm_resource_group.hub.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_public_ip" "fw_mgmt" {
  count               = var.enable_firewall ? 1 : 0
  name                = "pip-${var.name}-fw-mgmt"
  location            = var.location
  resource_group_name = azurerm_resource_group.hub.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_firewall_policy" "fw" {
  count               = var.enable_firewall ? 1 : 0
  name                = "afwp-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.hub.name
  sku                 = "Basic"
  tags                = var.tags
}

resource "azurerm_firewall_policy_rule_collection_group" "aks" {
  count              = var.enable_firewall ? 1 : 0
  name               = "rcg-aks-egress"
  firewall_policy_id = azurerm_firewall_policy.fw[0].id
  priority           = 200

  network_rule_collection {
    name     = "aks-network"
    priority = 100
    action   = "Allow"

    rule {
      name                  = "ntp"
      protocols             = ["UDP"]
      source_addresses      = [var.spoke_address_space]
      destination_addresses = ["*"]
      destination_ports     = ["123"]
    }
  }

  application_rule_collection {
    name     = "aks-required-fqdns"
    priority = 200
    action   = "Allow"

    rule {
      name              = "aks-and-platform"
      source_addresses  = [var.spoke_address_space]
      destination_fqdns = var.firewall_allowed_fqdns
      protocols {
        type = "Https"
        port = 443
      }
      protocols {
        type = "Http"
        port = 80
      }
    }
  }

  dynamic "nat_rule_collection" {
    for_each = var.dnat == null ? [] : [var.dnat]
    content {
      name     = "ingress-dnat"
      priority = 50
      action   = "Dnat"
      rule {
        name                = "admin-to-gateway-http"
        protocols           = ["TCP"]
        source_addresses    = ["${nat_rule_collection.value.admin_source_ip}/32"]
        destination_address = azurerm_public_ip.fw[0].ip_address
        destination_ports   = ["80"]
        translated_address  = nat_rule_collection.value.ingress_ip
        translated_port     = "80"
      }
    }
  }
}

resource "azurerm_firewall" "fw" {
  count               = var.enable_firewall ? 1 : 0
  name                = "afw-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.hub.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Basic"
  firewall_policy_id  = azurerm_firewall_policy.fw[0].id
  tags                = var.tags

  ip_configuration {
    name                 = "ipconfig"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.fw[0].id
  }

  management_ip_configuration {
    name                 = "mgmt"
    subnet_id            = azurerm_subnet.firewall_mgmt.id
    public_ip_address_id = azurerm_public_ip.fw_mgmt[0].id
  }

  depends_on = [azurerm_firewall_policy_rule_collection_group.aks]
}

resource "azurerm_monitor_diagnostic_setting" "fw" {
  count                          = var.enable_firewall ? 1 : 0
  name                           = "diag-fw"
  target_resource_id             = azurerm_firewall.fw[0].id
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.platform.id
  log_analytics_destination_type = "Dedicated"

  enabled_log { category = "AZFWApplicationRule" }
  enabled_log { category = "AZFWNetworkRule" }
  enabled_log { category = "AZFWNatRule" }
}
