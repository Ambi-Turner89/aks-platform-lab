# Built-in policies looked up by display name (portable across tenants; no hard-coded GUIDs).
data "azurerm_policy_set_definition" "pod_security_restricted" {
  display_name = "Kubernetes cluster pod security restricted standards for Linux-based workloads"
}

data "azurerm_policy_definition" "allowed_images" {
  display_name = "Kubernetes cluster containers should only use allowed images"
}

resource "azurerm_resource_policy_assignment" "pod_security" {
  name                 = "aks-pod-security-restricted"
  resource_id          = azurerm_kubernetes_cluster.aks.id
  policy_definition_id = data.azurerm_policy_set_definition.pod_security_restricted.id
  description          = "No privileged/root/hostPath pods outside system namespaces."

  parameters = jsonencode({
    effect             = { value = var.policy_effect }
    excludedNamespaces = { value = var.policy_excluded_namespaces }
  })
}

resource "azurerm_resource_policy_assignment" "allowed_images" {
  name                 = "aks-only-acr-images"
  resource_id          = azurerm_kubernetes_cluster.aks.id
  policy_definition_id = data.azurerm_policy_definition.allowed_images.id
  description          = "Workloads may only run images from this platform's ACR (which CI scans before push)."

  parameters = jsonencode({
    effect                      = { value = var.policy_effect }
    excludedNamespaces          = { value = var.policy_excluded_namespaces }
    allowedContainerImagesRegex = { value = "^${azurerm_container_registry.acr.login_server}/.+$" }
  })
}
