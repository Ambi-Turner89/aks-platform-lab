output "resource_group_name" { value = azurerm_resource_group.hub.name }
output "resource_group_id" { value = azurerm_resource_group.hub.id }
output "vnet_id" { value = azurerm_virtual_network.hub.id }
output "vnet_name" { value = azurerm_virtual_network.hub.name }
output "log_analytics_id" { value = azurerm_log_analytics_workspace.platform.id }
output "private_dns_zone_ids" { value = { for k, z in azurerm_private_dns_zone.zones : k => z.id } }
output "private_dns_zone_names" { value = { for k, z in azurerm_private_dns_zone.zones : k => z.name } }
output "firewall_private_ip" { value = var.enable_firewall ? azurerm_firewall.fw[0].ip_configuration[0].private_ip_address : null }
output "firewall_public_ip" { value = var.enable_firewall ? azurerm_public_ip.fw[0].ip_address : null }
