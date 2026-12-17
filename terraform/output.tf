output "resource_group_name" {
  description = "Name of the provisioned Azure AI Landing Zone resource group"
  value       = azurerm_resource_group.ai_lz.name
}

output "foundry_agent_delegated_subnet_id" {
  description = "Dedicated /24 subnet ID delegated for Azure AI Foundry Agent VNet injection"
  value       = module.network.foundry_agent_subnet_id
}

output "private_dns_zone_ids" {
  description = "Map of split-horizon Private DNS Zone IDs linked to the AI Spoke VNet"
  value       = module.network.private_dns_zone_ids
}

output "azure_openai_private_endpoint" {
  description = "Private Azure OpenAI / AI Foundry service endpoint (public access disabled)"
  value       = module.ai_foundry.openai_endpoint
}

output "apim_ai_gateway_url" {
  description = "Centralized APIM AI Gateway URL enforcing TPM quotas, Prompt Shields, and 429 PTU failover"
  value       = module.apim_gateway.gateway_url
}

output "aks_private_cluster_name" {
  description = "Private AKS cluster name hosting hardened MCP gateways and GPU/KEDA runtimes"
  value       = module.aks_runtime.cluster_name
}

