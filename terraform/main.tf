terraform {
  required_version = ">= 1.5.0"
  
  required_providers {
    jamfpro = {
      source  = "deploymenttheory/jamfpro"
      version = "~> 0.1.0"
    }
  }

  # Configure backend - uncomment and configure for your setup
  # backend "s3" {
  #   bucket = "jamf-msp-terraform-state"
  #   key    = "terraform.tfstate"
  #   region = "eu-west-2"
  #   encrypt = true
  # }
  
  # Or use Terraform Cloud
  # cloud {
  #   organization = "your-org"
  #   workspaces {
  #     name = "jamf-msp-automation"
  #   }
  # }
}

# Provider configuration - credentials passed via environment variables
provider "jamfpro" {
  instance_name = var.jamf_url
  client_id     = var.jamf_client_id
  client_secret = var.jamf_client_secret
  
  # Optional: Enable logging for debugging
  # log_level = "debug"
  # log_output_format = "json"
}

# Local variables for common settings
locals {
  common_tags = {
    managed_by  = "terraform"
    repository  = "jamf-msp-automation"
    environment = var.environment_name
  }
  
  # Standard naming convention
  naming_prefix = "${var.environment_name}-${var.client_name}"
}

# Import common module for shared configurations
module "common" {
  source = "./modules/common"
  
  environment_name = var.environment_name
  client_name      = var.client_name
  naming_prefix    = local.naming_prefix
}

# Jamf Pro module for device management
module "jamf_pro" {
  source = "./modules/jamf-pro"
  
  environment_name = var.environment_name
  client_name      = var.client_name
  naming_prefix    = local.naming_prefix
  
  # Pass through settings
  pro_settings = var.jamf_pro_settings
  
  # Import common resources
  common_scripts            = module.common.scripts
  common_extension_attributes = module.common.extension_attributes
}

# Jamf Protect module for security
module "jamf_protect" {
  source = "./modules/jamf-protect"
  
  environment_name = var.environment_name
  client_name      = var.client_name
  naming_prefix    = local.naming_prefix
  
  # Pass through settings
  protect_settings = var.jamf_protect_settings
}

# Data sources for validation
data "jamfpro_api_role" "admin" {
  name = "Administrator"
}

# Output important information
output "deployment_summary" {
  description = "Summary of deployed resources"
  value = {
    environment       = var.environment_name
    client           = var.client_name
    jamf_url         = var.jamf_url
    policies_count   = module.jamf_pro.policies_count
    profiles_count   = module.jamf_pro.profiles_count
    protect_policies = module.jamf_protect.policies_count
  }
}
