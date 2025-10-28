# Jamf Pro Module - Main Configuration
# Manages Jamf Pro resources including policies, profiles, scripts, and more

terraform {
  required_providers {
    jamfpro = {
      source  = "deploymenttheory/jamfpro"
      version = "~> 0.1.0"
    }
  }
}

# Local variables
locals {
  # Standard policy naming
  policy_prefix = "${var.naming_prefix}-policy"
  profile_prefix = "${var.naming_prefix}-profile"
  group_prefix = "${var.naming_prefix}-group"
}

# ============================================================================
# CONFIGURATION PROFILES
# ============================================================================

# FileVault Configuration Profile
resource "jamfpro_macos_configuration_profile" "filevault" {
  count = var.pro_settings.filevault_enabled ? 1 : 0
  
  name        = "${local.profile_prefix}-FileVault"
  description = "Enforces FileVault disk encryption"
  category    = "Security"
  level       = "System"
  
  # Scope to all computers
  scope {
    all_computers = true
  }
  
  # FileVault payload
  payloads = jsonencode({
    PayloadContent = [{
      PayloadType    = "com.apple.MCX.FileVault2"
      PayloadVersion = 1
      Enable         = "On"
      Defer          = true
      UseRecoveryKey = true
      ShowRecoveryKey = false
      
      # Escrow to Jamf Pro
      OutputPath = ""
    }]
  })
}

# Passcode Policy Configuration Profile
resource "jamfpro_macos_configuration_profile" "passcode" {
  name        = "${local.profile_prefix}-Passcode-Policy"
  description = "Enforces passcode complexity requirements"
  category    = "Security"
  level       = "System"
  
  scope {
    all_computers = true
  }
  
  payloads = jsonencode({
    PayloadContent = [{
      PayloadType        = "com.apple.mobiledevice.passwordpolicy"
      PayloadVersion     = 1
      allowSimple        = var.pro_settings.password_complexity == "low"
      minLength          = var.pro_settings.password_complexity == "high" ? 12 : (var.pro_settings.password_complexity == "medium" ? 10 : 8)
      requireAlphanumeric = var.pro_settings.password_complexity != "low"
      minComplexChars    = var.pro_settings.password_complexity == "high" ? 2 : 1
      maxPINAgeInDays    = 90
      pinHistory         = 5
    }]
  })
}

# Gatekeeper Configuration Profile
resource "jamfpro_macos_configuration_profile" "gatekeeper" {
  count = var.pro_settings.gatekeeper_enabled ? 1 : 0
  
  name        = "${local.profile_prefix}-Gatekeeper"
  description = "Enforces Gatekeeper for application security"
  category    = "Security"
  level       = "System"
  
  scope {
    all_computers = true
  }
  
  payloads = jsonencode({
    PayloadContent = [{
      PayloadType    = "com.apple.systempolicy.control"
      PayloadVersion = 1
      EnableAssessment = true
      AllowIdentifiedDevelopers = true
    }]
  })
}

# Remote Management Configuration Profile
resource "jamfpro_macos_configuration_profile" "remote_management" {
  name        = "${local.profile_prefix}-Remote-Management"
  description = "Controls remote desktop and SSH access"
  category    = "Management"
  level       = "System"
  
  scope {
    all_computers = true
  }
  
  payloads = jsonencode({
    PayloadContent = [
      {
        PayloadType    = "com.apple.RemoteDesktop"
        PayloadVersion = 1
        ARD_AllLocalUsers = var.pro_settings.enable_remote_desktop
      },
      {
        PayloadType    = "com.apple.MCX"
        PayloadVersion = 1
        sshd = var.pro_settings.enable_ssh_access ? "on" : "off"
      }
    ]
  })
}

# ============================================================================
# POLICIES
# ============================================================================

# Software Update Policy
resource "jamfpro_policy" "software_updates" {
  count = var.pro_settings.enable_automatic_updates ? 1 : 0
  
  name        = "${local.policy_prefix}-Software-Updates"
  enabled     = true
  trigger     = "RECURRING_CHECK_IN"
  frequency   = "Once every day"
  
  category {
    name = "Updates"
  }
  
  scope {
    all_computers = true
  }
  
  # Software update payload
  package_configuration {
    packages = []
    distribution_point = "default"
  }
  
  # Maintenance window
  maintenance {
    recon = true
  }
}

# Inventory Update Policy
resource "jamfpro_policy" "inventory_update" {
  name        = "${local.policy_prefix}-Inventory-Update"
  enabled     = true
  trigger     = "RECURRING_CHECK_IN"
  frequency   = "Once every day"
  
  category {
    name = "Maintenance"
  }
  
  scope {
    all_computers = true
  }
  
  maintenance {
    recon = true
    reset_name = false
    install_all_cached_packages = false
    heal = false
    prebindings = false
    permissions = false
    byhost = false
    system_cache = false
    user_cache = false
    verify = false
  }
}

# Self Service Policy - Sample Application
resource "jamfpro_policy" "self_service_example" {
  name        = "${local.policy_prefix}-Self-Service-Example"
  enabled     = true
  trigger     = "USER_INITIATED"
  
  category {
    name = "Self Service"
  }
  
  # Self Service configuration
  self_service {
    use_for_self_service = true
    install_button_text  = "Install"
    reinstall_button_text = "Reinstall"
    self_service_display_name = var.pro_settings.self_service_branding != null ? var.pro_settings.self_service_branding.display_name : "Self Service"
    feature_on_main_page = false
  }
  
  scope {
    all_computers = false
  }
}

# ============================================================================
# SMART GROUPS
# ============================================================================

# Computers without FileVault
resource "jamfpro_computer_group" "no_filevault" {
  count = var.pro_settings.filevault_enabled ? 1 : 0
  
  name = "${local.group_prefix}-No-FileVault"
  is_smart = true
  
  criteria {
    name         = "FileVault 2 Status"
    priority     = 0
    and_or       = "and"
    search_type  = "is not"
    value        = "Encrypted"
  }
}

# Computers with outdated OS
resource "jamfpro_computer_group" "outdated_os" {
  name = "${local.group_prefix}-Outdated-OS"
  is_smart = true
  
  criteria {
    name         = "Operating System Version"
    priority     = 0
    and_or       = "and"
    search_type  = "less than"
    value        = "14.0"  # Update as needed
  }
}

# All macOS devices (for reporting)
resource "jamfpro_computer_group" "all_macos" {
  name = "${local.group_prefix}-All-macOS"
  is_smart = true
  
  criteria {
    name         = "Operating System"
    priority     = 0
    and_or       = "and"
    search_type  = "like"
    value        = "macOS"
  }
}

# ============================================================================
# SCRIPTS (using common scripts from parent module)
# ============================================================================

# Additional environment-specific scripts can be added here
resource "jamfpro_script" "environment_specific" {
  name     = "${var.naming_prefix}-custom-script"
  script_contents = <<-EOT
    #!/bin/zsh
    # Environment-specific script for ${var.environment_name}
    echo "Running custom script for ${var.client_name}"
  EOT
  
  category = "Custom"
  info     = "Custom script for ${var.environment_name}"
  notes    = "Managed by Terraform"
  os_requirements = "macOS"
  priority = "After"
}

# ============================================================================
# OUTPUTS
# ============================================================================

output "policies_count" {
  description = "Number of policies deployed"
  value       = length(concat(
    [jamfpro_policy.inventory_update],
    var.pro_settings.enable_automatic_updates ? [jamfpro_policy.software_updates[0]] : [],
    [jamfpro_policy.self_service_example]
  ))
}

output "profiles_count" {
  description = "Number of configuration profiles deployed"
  value       = length(concat(
    [jamfpro_macos_configuration_profile.passcode],
    [jamfpro_macos_configuration_profile.remote_management],
    var.pro_settings.filevault_enabled ? [jamfpro_macos_configuration_profile.filevault[0]] : [],
    var.pro_settings.gatekeeper_enabled ? [jamfpro_macos_configuration_profile.gatekeeper[0]] : []
  ))
}

output "groups" {
  description = "Smart groups created"
  value = {
    all_macos    = jamfpro_computer_group.all_macos.name
    outdated_os  = jamfpro_computer_group.outdated_os.name
    no_filevault = var.pro_settings.filevault_enabled ? jamfpro_computer_group.no_filevault[0].name : null
  }
}
