resource "azurerm_kubernetes_cluster" "aks" {
  name                = "aks-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.spoke.name
  node_resource_group = "rg-${var.name}-nodes"
  dns_prefix          = var.name
  kubernetes_version  = var.kubernetes_version
  sku_tier            = "Free" # PROD: "Standard" for the uptime SLA
  tags                = var.tags

  # --- API server: private only. No public endpoint, no public FQDN. ---
  private_cluster_enabled             = true
  private_cluster_public_fqdn_enabled = false
  private_dns_zone_id                 = var.hub.private_dns_zone_ids["aks"] # central zone in the hub
  run_command_enabled                 = true                                # break-glass path: az aks command invoke

  # --- Identity: Entra only, Azure RBAC, no static admin kubeconfig ---
  local_account_disabled            = true
  role_based_access_control_enabled = true
  azure_active_directory_role_based_access_control {
    azure_rbac_enabled = true
    tenant_id          = data.azurerm_client_config.current.tenant_id
  }
  oidc_issuer_enabled       = true
  workload_identity_enabled = true

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aks.id]
  }

  # --- Upgrades inside a window ---
  automatic_upgrade_channel = "patch"
  node_os_upgrade_channel   = "NodeImage"

  maintenance_window_auto_upgrade {
    frequency   = "Weekly"
    interval    = 1
    duration    = 4
    day_of_week = "Sunday"
    start_time  = "02:00"
    utc_offset  = var.maintenance_utc_offset
  }

  maintenance_window_node_os {
    frequency   = "Weekly"
    interval    = 1
    duration    = 4
    day_of_week = "Sunday"
    start_time  = "02:00"
    utc_offset  = var.maintenance_utc_offset
  }

  default_node_pool {
    name                         = "system"
    vm_size                      = var.system_vm_size
    node_count                   = 2 # 2x2 vCPU fills the free-trial 4 vCPU quota. PROD: 3 across zones + autoscaling
    vnet_subnet_id               = azurerm_subnet.nodes.id
    os_sku                       = "AzureLinux"
    os_disk_type                 = "Managed"
    os_disk_size_gb              = 30
    max_pods                     = 110
    only_critical_addons_enabled = var.system_critical_addons_only
    temporary_name_for_rotation  = "systemtmp"
    tags                         = var.tags

    upgrade_settings {
      max_surge = "1"
      # Set by AKS on the CLI-created pool. Unsetting it FORCES CLUSTER REPLACEMENT in azurerm.
      undrainable_node_behavior = "Schedule"
    }
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_data_plane  = "cilium"
    network_policy      = "cilium"
    pod_cidr            = "192.168.0.0/16"
    service_cidr        = "172.16.0.0/16"
    dns_service_ip      = "172.16.0.10"
    load_balancer_sku   = "standard"
    outbound_type       = var.egress_via_firewall ? "userDefinedRouting" : "loadBalancer"
  }

  # --- Platform add-ons ---
  key_vault_secrets_provider {
    secret_rotation_enabled = true
  }

  azure_policy_enabled         = true
  image_cleaner_enabled        = true
  image_cleaner_interval_hours = 48

  oms_agent {
    log_analytics_workspace_id      = var.hub.log_analytics_id
    msi_auth_for_monitoring_enabled = true
  }

  monitor_metrics {} # Managed Prometheus (see monitoring.tf)

  depends_on = [
    azurerm_role_assignment.aks_vnet,
    azurerm_role_assignment.aks_route_table,
    azurerm_role_assignment.aks_private_dns,
    azurerm_subnet_route_table_association.nodes,
    azurerm_private_dns_zone_virtual_network_link.spoke,
    azurerm_virtual_network_peering.spoke_to_hub,
  ]

  lifecycle {
    ignore_changes = [kubernetes_version, default_node_pool[0].orchestrator_version]
  }
}

# Spot: scales from zero, cheap, can be evicted. Stateless/batch only.
resource "azurerm_kubernetes_cluster_node_pool" "spot" {
  count                 = var.enable_spot_pool ? 1 : 0
  name                  = "spot"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.aks.id
  vm_size               = var.spot_vm_size
  mode                  = "User"
  priority              = "Spot"
  eviction_policy       = "Delete"
  spot_max_price        = -1
  auto_scaling_enabled  = true
  min_count             = 0
  max_count             = var.spot_max_count
  vnet_subnet_id        = azurerm_subnet.nodes.id
  os_sku                = "AzureLinux"
  os_disk_type          = "Managed"
  os_disk_size_gb       = 30
  tags                  = var.tags

  node_labels = { "kubernetes.azure.com/scalesetpriority" = "spot" }
  node_taints = ["kubernetes.azure.com/scalesetpriority=spot:NoSchedule"]

  lifecycle {
    ignore_changes = [node_count, orchestrator_version]
  }
}

# Control-plane logs: who did what (audit) and Entra sign-ins (guard).
resource "azurerm_monitor_diagnostic_setting" "aks" {
  name                           = "diag-aks"
  target_resource_id             = azurerm_kubernetes_cluster.aks.id
  log_analytics_workspace_id     = var.hub.log_analytics_id
  log_analytics_destination_type = "Dedicated"

  enabled_log { category = "kube-audit-admin" } # writes only; full kube-audit is very noisy/expensive
  enabled_log { category = "guard" }
}

# GitOps engine (Flux v2) as a managed AKS extension. Configured in the env root.
resource "azurerm_kubernetes_cluster_extension" "flux" {
  name           = "flux"
  cluster_id     = azurerm_kubernetes_cluster.aks.id
  extension_type = "microsoft.flux"
}
