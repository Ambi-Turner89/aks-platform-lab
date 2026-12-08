# Azure side of tenant onboarding. The Kubernetes side (namespace, quota, network policy,
# service account) comes from gitops/tenants/<name>, copied from gitops/tenants/_template.

resource "azurerm_user_assigned_identity" "app" {
  name                = "id-tenant-${var.name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = merge(var.tags, { tenant = var.name })
}

# Trust ONE service account in ONE namespace. Nothing else can use this identity.
resource "azurerm_federated_identity_credential" "app" {
  name                = "fic-${var.name}-${var.service_account}"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.app.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.oidc_issuer_url
  subject             = "system:serviceaccount:${var.name}:${var.service_account}"
}

# Lab: one shared vault. PROD: a vault per tenant (or per app), so this scope is the whole vault.
resource "azurerm_role_assignment" "kv_secrets_user" {
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# Team access is scoped to its own namespace via Azure RBAC — no cluster-wide rights.
resource "azurerm_role_assignment" "team_namespace_writer" {
  count                = var.team_group_object_id == null ? 0 : 1
  scope                = "${var.aks_id}/namespaces/${var.name}"
  role_definition_name = "Azure Kubernetes Service RBAC Writer"
  principal_id         = var.team_group_object_id
}
