variable "name"     { type = string }
variable "location" { type = string }
variable "tags"     { type = map(string) }

variable "address_space" {
  type    = string
  default = "10.20.0.0/16"
}

variable "ingress_ip" {
  description = "Static private IP for the internal Gateway load balancer (inside the ingress subnet)."
  type        = string
  default     = "10.20.4.10"
}

variable "hub" {
  description = "Outputs from the hub module."
  type = object({
    resource_group_name  = string
    vnet_id              = string
    vnet_name            = string
    log_analytics_id     = string
    private_dns_zone_ids = map(string)
    firewall_private_ip  = string
  })
}

variable "egress_via_firewall" {
  description = "true = UDR 0.0.0.0/0 -> hub firewall (outbound_type userDefinedRouting). Changing this may rebuild the cluster; GitOps restores the workloads."
  type        = bool
  default     = false
}

variable "admin_group_object_id" {
  description = "Entra group that gets cluster-admin via Azure RBAC."
  type        = string
}

variable "command_invoke_role_definition_id" {
  description = "Resource ID of the 'AKS Command Invoke' custom role (bootstrap output)."
  type        = string
}

variable "admin_source_ip" {
  description = "Your public IP. Only used for the Key Vault firewall so you can seed secrets. null = Key Vault fully private."
  type        = string
  default     = null
}

variable "ci_push_principal_id" {
  description = "Principal ID of the GitHub Actions identity allowed to push images to ACR."
  type        = string
  default     = null
}

variable "kubernetes_version" {
  type    = string
  default = null
}

variable "system_vm_size" {
  type    = string
  default = "Standard_D2s_v7"
}

variable "spot_vm_size" {
  type    = string
  default = "Standard_D2s_v7"
}

variable "enable_spot_pool" {
  description = "Spot user pool. Free-trial subscriptions can't use Spot VMs, so it's off by default."
  type        = bool
  default     = false
}

variable "spot_max_count" {
  type    = number
  default = 2
}

variable "system_critical_addons_only" {
  type    = bool
  default = false
}

variable "policy_effect" {
  description = "Audit first, then Deny once workloads are clean."
  type        = string
  default     = "Audit"
  validation {
    condition     = contains(["Audit", "Deny", "Disabled"], var.policy_effect)
    error_message = "policy_effect must be Audit, Deny or Disabled."
  }
}

variable "policy_excluded_namespaces" {
  description = "System namespaces that run Microsoft-managed images. Keep this list short and reviewed."
  type        = list(string)
  default     = ["kube-system", "gatekeeper-system", "azure-arc", "azure-extensions-usage-system", "flux-system", "aks-istio-system", "app-routing-system", "ingress"]
}

variable "alert_email" { type = string }

variable "maintenance_utc_offset" {
  type    = string
  default = "-07:00"
}
