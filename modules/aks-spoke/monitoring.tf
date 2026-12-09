# ---------- Container Insights: only the tables we use, 5-min interval ----------
locals {
  ci_streams = [
    "Microsoft-ContainerLogV2",
    "Microsoft-KubeEvents",
    "Microsoft-KubePodInventory",
    "Microsoft-KubeNodeInventory",
  ]
}

resource "azurerm_monitor_data_collection_rule" "ci" {
  name                = "MSCI-${var.location}-aks-${var.name}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = var.location
  tags                = var.tags

  destinations {
    log_analytics {
      workspace_resource_id = var.hub.log_analytics_id
      name                  = "ciworkspace"
    }
  }

  data_flow {
    streams      = local.ci_streams
    destinations = ["ciworkspace"]
  }

  data_sources {
    extension {
      name           = "ContainerInsightsExtension"
      extension_name = "ContainerInsights"
      streams        = local.ci_streams
      extension_json = jsonencode({
        dataCollectionSettings = {
          interval               = "5m"
          namespaceFilteringMode = "Exclude"
          namespaces             = ["kube-system", "gatekeeper-system", "aks-istio-system", "flux-system"]
          enableContainerLogV2   = true
        }
      })
    }
  }
}

resource "azurerm_monitor_data_collection_rule_association" "ci" {
  name                    = "ContainerInsightsExtension"
  target_resource_id      = azurerm_kubernetes_cluster.aks.id
  data_collection_rule_id = azurerm_monitor_data_collection_rule.ci.id
}

# ---------- Managed Prometheus ----------
resource "azurerm_monitor_workspace" "prom" {
  name                = "amw-${var.name}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = var.location
  tags                = var.tags
}

resource "azurerm_monitor_data_collection_endpoint" "prom" {
  name                = "dce-${var.name}-prom"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = var.location
  kind                = "Linux"
  tags                = var.tags
}

resource "azurerm_monitor_data_collection_rule" "prom" {
  name                        = "MSProm-${var.location}-${var.name}"
  resource_group_name         = azurerm_resource_group.spoke.name
  location                    = var.location
  data_collection_endpoint_id = azurerm_monitor_data_collection_endpoint.prom.id
  kind                        = "Linux"
  tags                        = var.tags

  destinations {
    monitor_account {
      monitor_account_id = azurerm_monitor_workspace.prom.id
      name               = "MonitoringAccount1"
    }
  }

  data_flow {
    streams      = ["Microsoft-PrometheusMetrics"]
    destinations = ["MonitoringAccount1"]
  }

  data_sources {
    prometheus_forwarder {
      streams = ["Microsoft-PrometheusMetrics"]
      name    = "PrometheusDataSource"
    }
  }
}

resource "azurerm_monitor_data_collection_rule_association" "prom_dce" {
  name                        = "configurationAccessEndpoint"
  target_resource_id          = azurerm_kubernetes_cluster.aks.id
  data_collection_endpoint_id = azurerm_monitor_data_collection_endpoint.prom.id
}

resource "azurerm_monitor_data_collection_rule_association" "prom_dcr" {
  name                    = "prom-dcra"
  target_resource_id      = azurerm_kubernetes_cluster.aks.id
  data_collection_rule_id = azurerm_monitor_data_collection_rule.prom.id
}

# ---------- Alerting: SLO-backing alerts (see docs/slo.md) ----------
resource "azurerm_monitor_action_group" "platform" {
  name                = "ag-${var.name}-platform"
  resource_group_name = azurerm_resource_group.spoke.name
  short_name          = "platform"
  tags                = var.tags

  email_receiver {
    name          = "oncall"
    email_address = var.alert_email
  }
}

resource "azurerm_monitor_alert_prometheus_rule_group" "slo" {
  name                = "prg-${var.name}-slo"
  location            = var.location
  resource_group_name = azurerm_resource_group.spoke.name
  cluster_name        = azurerm_kubernetes_cluster.aks.name
  scopes              = [azurerm_monitor_workspace.prom.id, azurerm_kubernetes_cluster.aks.id]
  rule_group_enabled  = true
  interval            = "PT1M"
  tags                = var.tags

  rule {
    alert       = "TenantDeploymentDegraded"
    enabled     = true
    severity    = 2
    for         = "PT5M"
    expression  = "kube_deployment_status_replicas_available{namespace!~\"kube-system|flux-system|gatekeeper-system|aks-istio-system|ingress\"} < kube_deployment_spec_replicas{namespace!~\"kube-system|flux-system|gatekeeper-system|aks-istio-system|ingress\"}"
    annotations = { description = "Deployment {{ $labels.namespace }}/{{ $labels.deployment }} has fewer available replicas than desired for 5m." }
    action { action_group_id = azurerm_monitor_action_group.platform.id }
  }

  rule {
    alert       = "PodCrashLooping"
    enabled     = true
    severity    = 3
    for         = "PT5M"
    expression  = "increase(kube_pod_container_status_restarts_total[15m]) > 3"
    annotations = { description = "{{ $labels.namespace }}/{{ $labels.pod }} restarted >3 times in 15m." }
    action { action_group_id = azurerm_monitor_action_group.platform.id }
  }

  rule {
    alert       = "NodeNotReady"
    enabled     = true
    severity    = 1
    for         = "PT5M"
    expression  = "kube_node_status_condition{condition=\"Ready\",status=\"true\"} == 0"
    annotations = { description = "Node {{ $labels.node }} not Ready for 5m." }
    action { action_group_id = azurerm_monitor_action_group.platform.id }
  }
}
