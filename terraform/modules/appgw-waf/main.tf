variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "appgw_subnet_id" { type = string }
variable "apim_private_ip" { type = string }
variable "ssl_certificate_data" {
  type      = string
  sensitive = true
}
variable "ssl_certificate_password" {
  type      = string
  sensitive = true
}

resource "azurerm_public_ip" "appgw_pip" {
  name                = "pip-ai-appgw-waf"
  resource_group_name = var.resource_group_name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
}

resource "azurerm_web_application_firewall_policy" "ai_waf" {
  name                = "wafpol-ai-gateway"
  resource_group_name = var.resource_group_name
  location            = var.location

  policy_settings {
    enabled                     = true
    mode                        = "Prevention"
    request_body_check          = true
    file_upload_limit_in_mb     = 100
    max_request_body_size_in_kb = 128
  }

  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = "3.2"
    }
  }
}

resource "azurerm_application_gateway" "ai_waf_gw" {
  name                = "appgw-ai-waf-prod"
  resource_group_name = var.resource_group_name
  location            = var.location
  firewall_policy_id  = azurerm_web_application_firewall_policy.ai_waf.id

  sku {
    name     = "WAF_v2"
    tier     = "WAF_v2"
    capacity = 2
  }

  # Disable request/response buffering so LLM SSE token streaming flows without latency spikes
  global {
    request_buffering_enabled  = false
    response_buffering_enabled = false
  }

  gateway_ip_configuration {
    name      = "appgw-ip-config"
    subnet_id = var.appgw_subnet_id
  }

  frontend_port {
    name = "https-port"
    port = 443
  }

  frontend_ip_configuration {
    name                 = "public-frontend-ip"
    public_ip_address_id = azurerm_public_ip.appgw_pip.id
  }

  ssl_certificate {
    name     = "ai-gateway-cert"
    data     = var.ssl_certificate_data
    password = var.ssl_certificate_password
  }

  backend_address_pool {
    name         = "apim-internal-pool"
    ip_addresses = [var.apim_private_ip]
  }

  probe {
    name                = "apim-health-probe"
    protocol            = "Https"
    path                = "/status-0123456789abcdef"
    host                = "api.ai.internal"
    interval            = 30
    timeout             = 30
    unhealthy_threshold = 3

    match {
      status_code = ["200-399"]
    }
  }

  backend_http_settings {
    name                  = "apim-sse-https-settings"
    cookie_based_affinity = "Disabled"
    port                  = 443
    protocol              = "Https"
    request_timeout       = 180 # Aligned with APIM timeout for long-running agentic reasoning
    host_name             = "api.ai.internal"
    probe_name            = "apim-health-probe"
  }

  http_listener {
    name                           = "https-listener"
    frontend_ip_configuration_name = "public-frontend-ip"
    frontend_port_name             = "https-port"
    protocol                       = "Https"
    ssl_certificate_name           = "ai-gateway-cert"
  }

  request_routing_rule {
    name                       = "route-to-apim-gateway"
    priority                   = 100
    rule_type                  = "Basic"
    http_listener_name         = "https-listener"
    backend_address_pool_name  = "apim-internal-pool"
    backend_http_settings_name = "apim-sse-https-settings"
  }
}

output "appgw_public_ip" {
  value = azurerm_public_ip.appgw_pip.ip_address
}
