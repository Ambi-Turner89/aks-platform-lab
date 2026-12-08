variable "name"     { type = string }
variable "location" { type = string }
variable "tags"     { type = map(string) }

variable "address_space" {
  type    = string
  default = "10.0.0.0/22"
}

variable "enable_firewall" {
  description = "Azure Firewall Basic (~$0.40/hr + 2 public IPs). Turn on for a session, then off."
  type        = bool
  default     = false
}

variable "firewall_allowed_fqdns" {
  description = "Egress allow-list for the spoke. Verify against learn.microsoft.com/azure/aks/outbound-rules-control-egress."
  type        = list(string)
}

variable "spoke_address_space" {
  description = "Source range for firewall rules."
  type        = string
}

variable "dnat" {
  description = "Optional DNAT: firewall public IP:80 -> internal ingress IP, only from admin_source_ip."
  type = object({
    admin_source_ip = string
    ingress_ip      = string
  })
  default = null
}

variable "log_daily_cap_gb" {
  type    = number
  default = 0.2
}
