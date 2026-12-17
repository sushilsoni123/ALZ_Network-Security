variable "management_group_id" { type = string }

resource "azurerm_policy_definition" "deny_ai_public_access" {
  name         = "deny-cognitive-public-network-access"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Deny Public Network Access on Azure AI & OpenAI Services"
  management_group_id = var.management_group_id

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.CognitiveServices/accounts" },
        { field = "Microsoft.CognitiveServices/accounts/publicNetworkAccess", notEquals = "Disabled" }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "deny_ai_local_auth" {
  name         = "deny-cognitive-local-key-auth"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Enforce Keyless Entra ID Auth on Azure AI Services"
  management_group_id = var.management_group_id

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.CognitiveServices/accounts" },
        { field = "Microsoft.CognitiveServices/accounts/disableLocalAuth", notEquals = "true" }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_management_group_policy_assignment" "ai_guardrails" {
  name                 = "assign-deny-ai-public-access"
  management_group_id  = var.management_group_id
  policy_definition_id = azurerm_policy_definition.deny_ai_public_access.id
}
