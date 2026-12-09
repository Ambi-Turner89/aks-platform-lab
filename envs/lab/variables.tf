variable "subscription_id" { type = string }

variable "location" {
  type    = string
  default = "centralus"
}

variable "prefix" {
  type    = string
  default = "akslab"
}

variable "owner"        { type = string }
variable "alert_email"  { type = string }

variable "monthly_budget" {
  type    = number
  default = 75
}

variable "admin_group_object_id" {
  description = "Object ID of the Entra group 'aks-lab-admins' (you are a member)."
  type        = string
}

variable "command_invoke_role_definition_id" {
  description = "From bootstrap output: the 'AKS Command Invoke' custom role ID."
  type        = string
}

variable "admin_source_ip" {
  description = "Your home public IP (curl ifconfig.me). Used ONLY for the Key Vault firewall and firewall DNAT. null = no public paths at all."
  type        = string
  default     = null
}

variable "ci_push_principal_id" {
  description = "From bootstrap output: principal ID of the GitHub image-push identity."
  type        = string
  default     = null
}

variable "enable_spot_pool" {
  description = "Spot user pool (not available on free-trial subscriptions)."
  type        = bool
  default     = false
}

variable "enable_firewall" {
  description = "Hub Azure Firewall Basic + forced tunnelling. ~$0.40/hr. Turn OFF after the session."
  type        = bool
  default     = false
}

variable "policy_effect" {
  type    = string
  default = "Audit"
}

variable "kubernetes_version" {
  type    = string
  default = null
}

variable "gitops_repo_url" {
  description = "HTTPS URL of THIS repo, e.g. https://github.com/you/aks-platform-lab. null = skip Flux config."
  type        = string
  default     = null
}

variable "gitops_branch" {
  type    = string
  default = "main"
}

variable "tenants" {
  description = "Self-service onboarding. Key = tenant/namespace name."
  type = map(object({
    service_account      = string
    team_group_object_id = optional(string)
  }))
  default = {
    demo = { service_account = "demo-api" }
  }
}
