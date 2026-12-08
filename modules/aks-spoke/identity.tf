data "azurerm_client_config" "current" {}

resource "azurerm_user_assigned_identity" "aks" {
  name                = "id-${var.name}-controlplane"
  location            = var.location
  resource_group_name = azurerm_resource_group.spoke.name
  tags                = var.tags
}

# Least privilege for the control plane: only what it manages.
resource "azurerm_role_assignment" "aks_vnet" {
  scope                = azurerm_virtual_network.spoke.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}

resource "azurerm_role_assignment" "aks_route_table" {
  count                = var.egress_via_firewall ? 1 : 0
  scope                = azurerm_route_table.egress[0].id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}

resource "azurerm_role_assignment" "aks_private_dns" {
  scope                = var.hub.private_dns_zone_ids["aks"]
  role_definition_name = "Private DNS Zone Contributor"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}

# Humans: an Entra group, never individuals.
resource "azurerm_role_assignment" "admins_cluster_admin" {
  scope                = azurerm_kubernetes_cluster.aks.id
  role_definition_name = "Azure Kubernetes Service RBAC Cluster Admin"
  principal_id         = var.admin_group_object_id
}

# `az aks command invoke` runs kubectl inside the private cluster.
# Custom role with only the two actions it needs, instead of Contributor.
resource "azurerm_role_definition" "command_invoke" {
  name        = "AKS Command Invoke (${var.name})"
  scope       = azurerm_resource_group.spoke.id
  description = "Run az aks command invoke against clusters in this resource group."

  permissions {
    actions = [
      "Microsoft.ContainerService/managedClusters/read",
      "Microsoft.ContainerService/managedClusters/runcommand/action",
      "Microsoft.ContainerService/managedClusters/commandResults/read",
    ]
  }

  assignable_scopes = [azurerm_resource_group.spoke.id]
}

resource "azurerm_role_assignment" "admins_command_invoke" {
  scope              = azurerm_kubernetes_cluster.aks.id
  role_definition_id = azurerm_role_definition.command_invoke.role_definition_resource_id
  principal_id       = var.admin_group_object_id
}
