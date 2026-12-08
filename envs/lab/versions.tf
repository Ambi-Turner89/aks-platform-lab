terraform {
  required_version = ">= 1.6.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.0" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
  }

  # Remote state created by /bootstrap. Values come from backend.hcl (local)
  # or -backend-config flags (CI). Auth is Entra ID; storage account keys are disabled.
  backend "azurerm" {
    use_azuread_auth = true # CI also sets ARM_USE_OIDC=true
  }
}

provider "azurerm" {
  subscription_id     = var.subscription_id
  storage_use_azuread = true
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}
