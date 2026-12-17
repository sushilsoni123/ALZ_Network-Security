variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "pe_subnet_id" { type = string }
variable "foundry_subnet_id" { type = string }
variable "private_dns_zone_ids" { type = map(string) }

resource "azurerm_cognitive_account" "ai_services" {
  name                          = "cog-ai-foundry-prod"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  kind                          = "AIServices"
  sku_name                      = "S0"
  custom_subdomain_name         = "cog-ai-foundry-prod-lz"
  public_network_access_enabled = false
  local_auth_enabled            = false # Keyless Entra ID Auth only

  identity { type = "SystemAssigned" }

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
}

# Data Zone PTU / Standard Model Deployment
resource "azurerm_cognitive_deployment" "gpt4o" {
  name                 = "gpt-4o-datazone"
  cognitive_account_id = azurerm_cognitive_account.ai_services.id

  model {
    format  = "OpenAI"
    name    = "gpt-4o"
    version = "2024-08-06"
  }

  sku {
    name     = "DataZoneStandard"
    capacity = 50
  }
}

# BYO Enterprise State: Azure AI Search (Vectors) & Cosmos DB (Agent Threads)
resource "azurerm_search_service" "byo_search" {
  name                          = "srch-byo-ai-prod"
  resource_group_name           = var.resource_group_name
  location                      = var.location
  sku                           = "standard"
  public_network_access_enabled = false
  local_auth_enabled            = false
  identity { type = "SystemAssigned" }
}

resource "azurerm_cosmosdb_account" "byo_threads" {
  name                          = "cosmos-byo-agent-state"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  public_network_access_enabled = false
  local_authentication_disabled = true

  consistency_policy { consistency_level = "Session" }
  geo_location {
    location          = var.location
    failover_priority = 0
  }
}

resource "azurerm_private_endpoint" "ai_pe" {
  name                = "pe-ai-foundry"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.pe_subnet_id

  private_service_connection {
    name                           = "psc-ai-foundry"
    private_connection_resource_id = azurerm_cognitive_account.ai_services.id
    subresource_names              = ["account"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name = "pdns-ai"
    private_dns_zone_ids = [
      var.private_dns_zone_ids["https://azure.com"],
      var.private_dns_zone_ids["https://azure.com"]
    ]
  }
}

output "openai_endpoint" { value = azurerm_cognitive_account.ai_services.endpoint }
