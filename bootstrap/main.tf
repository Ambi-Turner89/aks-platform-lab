# One-time, run from your laptop with LOCAL state (chicken-and-egg: this creates the remote state store).
# Creates: state storage (no shared keys) + three GitHub OIDC identities with least privilege.
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.0" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
  }
}

provider "azurerm" {
  subscription_id     = var.subscription_id
  storage_use_azuread = true
  features {}
}

variable "subscription_id" { type = string }
variable "github_repo" {
  description = "owner/repo, e.g. smartz/aks-platform-lab"
  type        = string
}
variable "location" {
  type    = string
  default = "centralus"
}

data "azurerm_subscription" "current" {}
data "azurerm_client_config" "current" {}

resource "random_string" "sa" {
  length  = 8
  upper   = false
  special = false
}

resource "azurerm_resource_group" "state" {
  name     = "rg-tfstate"
  location = var.location
  tags     = { purpose = "terraform-state", managed_by = "terraform-bootstrap" }
}

# trivy:ignore:AZU-0012 Accepted (lab): GitHub-hosted runners use unpredictable IPs, so a network
# allow-list would lock CI out of state. Compensating: Entra-only (shared keys off), RBAC to 3 identities,
# TLS1.2, versioning + soft delete. PROD: private endpoint + self-hosted runners in the VNet.
resource "azurerm_storage_account" "state" {
  name                            = "tfstate${random_string.sa.result}"
  resource_group_name             = azurerm_resource_group.state.name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "GRS" # state survives a regional outage
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false # Entra ID only
  allow_nested_items_to_be_public = false
  https_traffic_only_enabled      = true

  blob_properties {
    versioning_enabled = true # roll back a corrupted state file
    delete_retention_policy { days = 14 }
    container_delete_retention_policy { days = 14 }
  }
}

resource "azurerm_storage_container" "state" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.state.id
  container_access_type = "private"
  depends_on            = [azurerm_role_assignment.me_state] # shared keys are off, so I need data-plane RBAC first
}

# You (running bootstrap) also need data-plane access to state.
resource "azurerm_role_assignment" "me_state" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

# ---------- GitHub OIDC identities (no client secrets anywhere) ----------
locals {
  issuer = "https://token.actions.githubusercontent.com"
  identities = {
    # Read-only: PR plans + nightly drift detection
    plan = {
      subjects = {
        pr   = "repo:${var.github_repo}:pull_request"
        main = "repo:${var.github_repo}:ref:refs/heads/main"
      }
    }
    # Write: only from the protected 'lab' environment (required reviewer = you)
    apply = {
      subjects = { env = "repo:${var.github_repo}:environment:lab" }
    }
    # Image push only, from main
    push = {
      subjects = { main = "repo:${var.github_repo}:ref:refs/heads/main" }
    }
  }
  fics = merge([
    for id, cfg in local.identities : {
      for k, s in cfg.subjects : "${id}-${k}" => { identity = id, subject = s }
    }
  ]...)
}

resource "azurerm_user_assigned_identity" "gh" {
  for_each            = local.identities
  name                = "id-github-${each.key}"
  location            = var.location
  resource_group_name = azurerm_resource_group.state.name
}

resource "azurerm_federated_identity_credential" "gh" {
  for_each            = local.fics
  name                = each.key
  resource_group_name = azurerm_resource_group.state.name
  parent_id           = azurerm_user_assigned_identity.gh[each.value.identity].id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = local.issuer
  subject             = each.value.subject
}

# ---------- Platform custom roles (defined once by an Owner; pipelines only ASSIGN them) ----------
# `az aks command invoke` needs only these actions. Defining roles is a privileged, rare action,
# so it lives here rather than giving the pipeline identity roleDefinitions/write.
resource "azurerm_role_definition" "aks_command_invoke" {
  name        = "AKS Command Invoke"
  scope       = data.azurerm_subscription.current.id
  description = "Run az aks command invoke (kubectl inside private clusters). Nothing else."

  permissions {
    actions = [
      "Microsoft.ContainerService/managedClusters/read",
      "Microsoft.ContainerService/managedClusters/runcommand/action",
      "Microsoft.ContainerService/managedClusters/commandResults/read",
    ]
  }

  assignable_scopes = [data.azurerm_subscription.current.id]
}

# plan: read everything, lock state, read AKS cluster metadata (azurerm needs listClusterUserCredential).
resource "azurerm_role_assignment" "plan" {
  for_each = {
    reader   = { scope = data.azurerm_subscription.current.id, role = "Reader" }
    aks_user = { scope = data.azurerm_subscription.current.id, role = "Azure Kubernetes Service Cluster User Role" }
    state    = { scope = azurerm_storage_account.state.id, role = "Storage Blob Data Contributor" }
  }
  scope                = each.value.scope
  role_definition_name = each.value.role
  principal_id         = azurerm_user_assigned_identity.gh["plan"].principal_id
}

# apply: Contributor + RBAC admin on the lab subscription.
# PROD: constrain "Role Based Access Control Administrator" with an ABAC condition that
# only allows assigning the specific roles the platform uses (see docs/roadmap.md).
resource "azurerm_role_assignment" "apply" {
  for_each = {
    contributor = { scope = data.azurerm_subscription.current.id, role = "Contributor" }
    rbac_admin  = { scope = data.azurerm_subscription.current.id, role = "Role Based Access Control Administrator" }
    policy      = { scope = data.azurerm_subscription.current.id, role = "Resource Policy Contributor" }
    state       = { scope = azurerm_storage_account.state.id, role = "Storage Blob Data Contributor" }
  }
  scope                = each.value.scope
  role_definition_name = each.value.role
  principal_id         = azurerm_user_assigned_identity.gh["apply"].principal_id
}

output "tenant_id" { value = data.azurerm_client_config.current.tenant_id }
output "subscription_id" { value = var.subscription_id }
output "state_resource_group" { value = azurerm_resource_group.state.name }
output "state_storage_account" { value = azurerm_storage_account.state.name }
output "client_id_plan" { value = azurerm_user_assigned_identity.gh["plan"].client_id }
output "client_id_apply" { value = azurerm_user_assigned_identity.gh["apply"].client_id }
output "client_id_push" { value = azurerm_user_assigned_identity.gh["push"].client_id }
output "command_invoke_role_definition_id" { value = azurerm_role_definition.aks_command_invoke.role_definition_resource_id }
output "push_principal_id" { value = azurerm_user_assigned_identity.gh["push"].principal_id }
