resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

locals {
  flat = replace("${var.name}${random_string.suffix.result}", "-", "")
}

# ---------- Container registry ----------
# Basic SKU has no network rules/private endpoint (Premium does). Compensating controls:
# no admin user, no anonymous pull, push only by the CI identity, Azure Policy allows only this registry.
resource "azurerm_container_registry" "acr" {
  name                = "acr${local.flat}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = var.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = var.tags
}

resource "azurerm_role_assignment" "kubelet_acr_pull" {
  scope                            = azurerm_container_registry.acr.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_kubernetes_cluster.aks.kubelet_identity[0].object_id
  skip_service_principal_aad_check = true
}

resource "azurerm_role_assignment" "ci_acr_push" {
  count                = var.ci_push_principal_id == null ? 0 : 1
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPush"
  principal_id         = var.ci_push_principal_id
}

# ---------- Key Vault: private endpoint, firewall default-deny ----------
resource "azurerm_key_vault" "kv" {
  name                          = substr("kv-${local.flat}", 0, 24)
  location                      = var.location
  resource_group_name           = azurerm_resource_group.spoke.name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "standard"
  enable_rbac_authorization     = true
  soft_delete_retention_days    = 7
  purge_protection_enabled      = false # PROD: true. Off so the lab can be destroyed and rebuilt.
  public_network_access_enabled = var.admin_source_ip != null
  tags                          = var.tags

  network_acls {
    default_action = "Deny"
    bypass         = "None"
    ip_rules       = var.admin_source_ip == null ? [] : ["${var.admin_source_ip}/32"]
  }
}

resource "azurerm_private_endpoint" "kv" {
  name                = "pe-${azurerm_key_vault.kv.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.spoke.name
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = var.tags

  private_service_connection {
    name                           = "kv"
    private_connection_resource_id = azurerm_key_vault.kv.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [var.hub.private_dns_zone_ids["keyvault"]]
  }
}

# Admins manage secret *values* out-of-band (never in Terraform state).
resource "azurerm_role_assignment" "admins_kv_officer" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.admin_group_object_id
}
