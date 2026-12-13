locals {
  name = "${var.prefix}-${var.location}"
  tags = {
    env        = "lab"
    owner      = var.owner
    managed_by = "terraform"
    repo       = "aks-platform-lab"
  }

  hub_address_space   = "10.0.0.0/22"
  spoke_address_space = "10.20.0.0/16"
  ingress_ip          = "10.20.4.10"

  # Egress allow-list for the firewall. Source of truth:
  # https://learn.microsoft.com/azure/aks/outbound-rules-control-egress
  firewall_allowed_fqdns = [
    # AKS core
    "mcr.microsoft.com", "*.data.mcr.microsoft.com", "mcr-0001.mcr-msedge.net",
    "management.azure.com", "login.microsoftonline.com",
    "packages.microsoft.com", "acs-mirror.azureedge.net", "packages.aks.azure.com",
    # Monitoring (Container Insights + Managed Prometheus)
    "*.ods.opinsights.azure.com", "*.oms.opinsights.azure.com", "dc.services.visualstudio.com",
    "*.monitoring.azure.com", "global.handler.control.monitor.azure.com",
    "*.handler.control.monitor.azure.com", "*.ingest.monitor.azure.com",
    "*.metrics.ingest.monitor.azure.com",
    # Azure Policy add-on
    "data.policy.core.windows.net", "store.policy.core.windows.net",
    # Flux extension + pulling this repo
    "${var.location}.dp.kubernetesconfiguration.azure.com", "github.com", "*.githubusercontent.com",
    # Our ACR (Basic SKU serves layers from blob storage)
    "*.azurecr.io", "*.blob.core.windows.net",
  ]
}

module "hub" {
  source = "../../modules/hub" # after first release: git::https://github.com/<you>/aks-platform-lab.git//modules/hub?ref=hub/v1.0.0

  name                   = local.name # per-region, so a DR region can coexist
  location               = var.location
  tags                   = local.tags
  address_space          = local.hub_address_space
  spoke_address_space    = local.spoke_address_space
  enable_firewall        = var.enable_firewall
  firewall_allowed_fqdns = local.firewall_allowed_fqdns
  dnat = (var.enable_firewall && var.admin_source_ip != null) ? {
    admin_source_ip = var.admin_source_ip
    ingress_ip      = local.ingress_ip
  } : null
}

module "spoke" {
  source = "../../modules/aks-spoke" # after first release: ...//modules/aks-spoke?ref=aks-spoke/v1.0.0

  name                  = local.name
  location              = var.location
  tags                  = local.tags
  address_space         = local.spoke_address_space
  ingress_ip            = local.ingress_ip
  hub                   = module.hub
  egress_via_firewall   = var.enable_firewall
  enable_spot_pool      = var.enable_spot_pool
  admin_group_object_id = var.admin_group_object_id
  admin_source_ip       = var.admin_source_ip

  command_invoke_role_definition_id = var.command_invoke_role_definition_id

  ci_push_principal_id = var.ci_push_principal_id
  kubernetes_version   = var.kubernetes_version
  policy_effect        = var.policy_effect
  alert_email          = var.alert_email
}

module "tenant" {
  source   = "../../modules/tenant"
  for_each = var.tenants

  name                 = each.key
  service_account      = each.value.service_account
  team_group_object_id = each.value.team_group_object_id
  aks_id               = module.spoke.aks_id
  oidc_issuer_url      = module.spoke.oidc_issuer_url
  key_vault_id         = module.spoke.key_vault_id
  resource_group_name  = module.spoke.resource_group_name
  location             = var.location
  tags                 = local.tags
}

# ---------- GitOps: Flux pulls gitops/ from this repo ----------
# Terraform only talks to Azure Resource Manager, never to the (private) Kubernetes API.
# Values Terraform knows (identities, vault, registry) are injected with Flux post-build substitution.
locals {
  flux_vars = merge(
    {
      acr_login_server = module.spoke.acr_login_server
      key_vault_name   = module.spoke.key_vault_name
      azure_tenant_id  = module.spoke.tenant_id
      ingress_ip       = local.ingress_ip
    },
    { for k, t in module.tenant : "${k}_client_id" => t.client_id }
  )
}

resource "azurerm_kubernetes_flux_configuration" "platform" {
  count      = var.gitops_repo_url == null ? 0 : 1
  name       = "platform"
  cluster_id = module.spoke.aks_id
  namespace  = "flux-system"
  scope      = "cluster"

  git_repository {
    url                      = var.gitops_repo_url
    reference_type           = "branch"
    reference_value          = var.gitops_branch
    sync_interval_in_seconds = 120
  }

  kustomizations {
    name                       = "platform"
    path                       = "./gitops/platform"
    garbage_collection_enabled = true
    sync_interval_in_seconds   = 120
    post_build {
      substitute = local.flux_vars
    }
  }

  kustomizations {
    name                       = "tenants"
    path                       = "./gitops/tenants"
    depends_on                 = ["platform"]
    garbage_collection_enabled = true
    sync_interval_in_seconds   = 120
    post_build {
      substitute = local.flux_vars
    }
  }

  depends_on = [module.spoke]
}

# ---------- Cost guardrail on every lab resource group ----------
# One budget per lab resource group (hub holds the firewall, so it gets one too).
# IDs come straight from module outputs. (A data source with depends_on made Terraform
# re-read it at apply time and plan to REPLACE the budgets on every module change.)
locals {
  budget_resource_groups = {
    hub   = module.hub.resource_group_id
    spoke = module.spoke.resource_group_id
  }
}

resource "azurerm_consumption_budget_resource_group" "lab" {
  for_each          = local.budget_resource_groups
  name              = "budget-${local.name}-${each.key}"
  resource_group_id = each.value
  amount            = each.key == "hub" ? var.monthly_budget / 2 : var.monthly_budget
  time_grain        = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", timestamp())
  }

  notification {
    enabled        = true
    threshold      = 50
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = [var.alert_email]
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThan"
    threshold_type = "Forecasted"
    contact_emails = [var.alert_email]
  }

  lifecycle {
    ignore_changes = [time_period]
  }
}
