variable "name" {
  description = "Tenant (team/app) name. Lowercase letters/numbers only; also the namespace."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,20}$", var.name))
    error_message = "Use 2-21 lowercase letters/numbers, starting with a letter."
  }
}
variable "service_account"      { type = string }
variable "team_group_object_id" {
  description = "Entra group for the team. Gets write access to its namespace only. null = none."
  type        = string
  default     = null
}
variable "aks_id"              { type = string }
variable "oidc_issuer_url"     { type = string }
variable "key_vault_id"        { type = string }
variable "resource_group_name" { type = string }
variable "location"            { type = string }
variable "tags"                { type = map(string) }
