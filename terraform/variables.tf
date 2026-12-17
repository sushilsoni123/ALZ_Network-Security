variable "environment" {
  description = "Deployment environment name (e.g., dev, uat, prod)"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "uat", "prod"], var.environment)
    error_message = "Environment must be one of: dev, uat, or prod."
  }
}

variable "location" {
  description = "Primary Azure region for the AI Landing Zone"
  type        = string
  default     = "eastus2"
}

variable "secondary_location" {
  description = "Secondary Azure region for PTU-to-PayGo 429 spillover routing"
  type        = string
  default     = "swedencentral"
}

variable "management_group_id" {
  description = "Target Azure Management Group ID where preventive AI governance policies are assigned"
  type        = string
}

variable "vnet_address_space" {
  description = "CIDR block for the Zero-Trust AI Spoke VNet"
  type        = list(string)
  default     = ["10.100.0.0/16"]
}

