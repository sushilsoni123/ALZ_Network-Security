variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "vnet_address_space" { default = ["10.100.0.0/16"] }

resource "azurerm_virtual_network" "ai_spoke" {
  name                = "vnet-ai-spoke"
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = var.vnet_address_space
}

resource "azurerm_subnet" "private_endpoints" {
  name                 = "snet-private-endpoints"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.ai_spoke.name
  address_prefixes     = ["10.100.1.0/24"]
}

# Dedicated /24 subnet delegated for Foundry Agent VNet Injection (prevents IP exhaustion)
resource "azurerm_subnet" "foundry_agents" {
  name                 = "snet-foundry-agents"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.ai_spoke.name
  address_prefixes     = ["10.100.2.0/24"]

  delegation {
    name = "foundry-env-delegation"
    service_delegation {
      name    = "Microsoft.App/environments"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

resource "azurerm_subnet" "apim" {
  name                 = "snet-apim-gateway"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.ai_spoke.name
  address_prefixes     = ["10.100.3.0/24"]
}

resource "azurerm_subnet" "aks" {
  name                 = "snet-aks-runtime"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.ai_spoke.name
  address_prefixes     = ["10.100.4.0/22"]
}

resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.ai_spoke.name
  address_prefixes     = ["10.100.8.0/26"]
}

# Split-Horizon Private DNS Zones for AI Foundry, OpenAI, Search, Cosmos & Storage
locals {
  dns_zones = [
    "https://azure.com",
    "https://azure.com",
    "privatelink.search.windows.net",
    "https://azure.com",
    "privatelink.blob.core.windows.net",
    "privatelink.vaultcore.azure.net"
  ]
}

resource "azurerm_private_dns_zone" "ai_zones" {
  for_each            = toset(local.dns_zones)
  name                = each.value
  resource_group_name = var.resource_group_name
}

resource "azurerm_private_dns_zone_virtual_network_link" "links" {
  for_each              = azurerm_private_dns_zone.ai_zones
  name                  = "link-${replace(each.key, ".", "-")}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = each.value.name
  virtual_network_id    = azurerm_virtual_network.ai_spoke.id
}

# UDR forcing all AKS/Agent outbound egress through Azure Firewall
resource "azurerm_route_table" "egress_lock" {
  name                = "rt-ai-egress-firewall"
  location            = var.location
  resource_group_name = var.resource_group_name

  route {
    name                   = "default-to-azfw"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = "10.100.8.4"
  }
}

resource "azurerm_subnet_route_table_association" "aks_udr" {
  subnet_id      = azurerm_subnet.aks.id
  route_table_id = azurerm_route_table.egress_lock.id
}

resource "azurerm_subnet" "appgw" {
  name                 = "snet-appgw-waf"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.ai_spoke.name
  address_prefixes     = ["10.100.9.0/24"]
}

output "appgw_subnet_id" {
  value = azurerm_subnet.appgw.id
}


output "pe_subnet_id" { value = azurerm_subnet.private_endpoints.id }
output "foundry_agent_subnet_id" { value = azurerm_subnet.foundry_agents.id }
output "apim_subnet_id" { value = azurerm_subnet.apim.id }
output "aks_subnet_id" { value = azurerm_subnet.aks.id }
output "private_dns_zone_ids" { value = { for k, v in azurerm_private_dns_zone.ai_zones : k => v.id } }
