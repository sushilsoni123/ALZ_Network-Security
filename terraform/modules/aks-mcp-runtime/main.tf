variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "aks_subnet_id" { type = string }
variable "pe_subnet_id" { type = string }

resource "azurerm_kubernetes_cluster" "ai_runtime" {
  name                      = "aks-ai-mcp-runtime"
  location                  = var.location
  resource_group_name       = var.resource_group_name
  dns_prefix                = "aks-ai-mcp"
  private_cluster_enabled   = true
  oidc_issuer_enabled       = true
  workload_identity_enabled = true
  azure_policy_enabled      = true

  default_node_pool {
    name           = "systempool"
    node_count     = 2
    vm_size        = "Standard_D4ds_v5"
    vnet_subnet_id = var.aks_subnet_id
  }

  network_profile {
    network_plugin    = "azure"
    network_policy    = "cilium"
    ebpf_data_plane   = "cilium"
    outbound_type     = "userDefinedRouting" # Forces all pod egress through Azure Firewall
  }

  identity { type = "SystemAssigned" }
}

# Dedicated Autoscaling Node Pool for GPU / Heavy Agent & MCP Runtimes
resource "azurerm_kubernetes_cluster_node_pool" "ai_gpu_pool" {
  name                  = "gpupool"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.ai_runtime.id
  vm_size               = "Standard_NC6s_v3"
  vnet_subnet_id        = var.aks_subnet_id
  auto_scaling_enabled  = true
  min_count             = 0
  max_count             = 3
  mode                  = "User"

  node_taints = ["sku=gpu:NoSchedule"]
}

output "cluster_name" {
  value = azurerm_kubernetes_cluster.ai_runtime.name
}
