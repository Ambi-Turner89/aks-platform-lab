output "resource_group"     { value = module.spoke.resource_group_name }
output "cluster_name"       { value = module.spoke.aks_name }
output "acr_name"           { value = module.spoke.acr_name }
output "acr_login_server"   { value = module.spoke.acr_login_server }
output "key_vault_name"     { value = module.spoke.key_vault_name }
output "ingress_ip"         { value = module.spoke.ingress_ip }
output "firewall_public_ip" { value = module.hub.firewall_public_ip }
output "tenant_client_ids"  { value = { for k, t in module.tenant : k => t.client_id } }
