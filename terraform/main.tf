terraform {
  required_version = ">= 1.9.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.10"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.0"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy = false
    }
  }
}

resource "azurerm_resource_group" "ai_lz" {
  name     = "rg-ai-landingzone-${var.environment}"
  location = var.location
}

module "governance" {
  source              = "./modules/governance-policy"
  management_group_id = var.management_group_id
}

module "network" {
  source              = "./modules/network-security"
  resource_group_name = azurerm_resource_group.ai_lz.name
  location            = azurerm_resource_group.ai_lz.location
  vnet_address_space  = var.vnet_address_space
}

module "appgw_waf" {
  source                   = "./modules/appgw-waf"
  resource_group_name      = azurerm_resource_group.ai_lz.name
  location                 = azurerm_resource_group.ai_lz.location
  appgw_subnet_id          = module.network.appgw_subnet_id
  apim_private_ip          = module.apim_gateway.private_ip_address
  ssl_certificate_data     = var.ssl_certificate_data
  ssl_certificate_password = var.ssl_certificate_password
}


module "ai_foundry" {
  source               = "./modules/ai-foundry-state"
  resource_group_name  = azurerm_resource_group.ai_lz.name
  location             = azurerm_resource_group.ai_lz.location
  pe_subnet_id         = module.network.pe_subnet_id
  foundry_subnet_id    = module.network.foundry_agent_subnet_id
  private_dns_zone_ids = module.network.private_dns_zone_ids
}

module "apim_gateway" {
  source                = "./modules/apim-ai-gateway"
  resource_group_name   = azurerm_resource_group.ai_lz.name
  location              = azurerm_resource_group.ai_lz.location
  apim_subnet_id        = module.network.apim_subnet_id
  primary_aoai_endpoint = module.ai_foundry.openai_endpoint
  secondary_aoai_region = var.secondary_location
}

module "aks_runtime" {
  source              = "./modules/aks-mcp-runtime"
  resource_group_name = azurerm_resource_group.ai_lz.name
  location            = azurerm_resource_group.ai_lz.location
  aks_subnet_id       = module.network.aks_subnet_id
  pe_subnet_id        = module.network.pe_subnet_id
}

