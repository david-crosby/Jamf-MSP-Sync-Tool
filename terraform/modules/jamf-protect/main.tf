# Jamf Protect Module - Main Configuration
# Manages Jamf Protect threat prevention and security policies

# Note: This module assumes jamf-protect provider is configured
# Currently using jamfpro provider as placeholder until official provider available

terraform {
  required_providers {
    jamfpro = {
      source  = "deploymenttheory/jamfpro"
      version = "~> 0.1.0"
    }
  }
}

locals {
  protect_prefix = "${var.naming_prefix}-protect"
  
  # Threat level mappings
  threat_levels = {
    low    = 1
    medium = 5
    high   = 9
  }
  
  threat_score = local.threat_levels[var.protect_settings.threat_prevention_level]
}

# ============================================================================
# JAMF PROTECT POLICIES
# ============================================================================

# Note: Jamf Protect configurations are typically managed via:
# 1. Jamf Protect Plans (in Jamf Pro)
# 2. Jamf Protect configuration profiles
# 3. API endpoints for analytics and action configs

# Threat Prevention Plan
resource "jamfpro_macos_configuration_profile" "protect_plan" {
  name        = "${local.protect_prefix}-Threat-Prevention"
  description = "Jamf Protect threat prevention configuration"
  category    = "Security"
  level       = "System"
  
  scope {
    all_computers = true
  }
  
  # Jamf Protect configuration payload
  # This would typically be a com.jamf.protect payload
  payloads = jsonencode({
    PayloadContent = [{
      PayloadType         = "com.jamf.protect"
      PayloadVersion      = 1
      PayloadIdentifier   = "com.jamf.protect.${var.environment_name}"
      
      # Threat Prevention Settings
      ThreatPrevention = {
        Enabled              = true
        PreventionLevel      = local.threat_score
        QuarantineMalware    = var.protect_settings.quarantine_malware
        BlockSuspicious      = var.protect_settings.block_suspicious_apps
        
        # Real-time protection
        RealTimeProtection   = true
        OnAccessScanning     = true
        CloudLookup          = true
      }
      
      # Unified Logging
      UnifiedLogs = {
        Enabled              = var.protect_settings.enable_unified_logs
        CollectionLevel      = "Standard"
        RetentionDays        = 30
      }
      
      # Network Monitoring
      NetworkMonitoring = {
        Enabled              = var.protect_settings.enable_network_monitoring
        MonitorDNS           = true
        MonitorHTTP          = true
        BlockMaliciousDomains = true
      }
      
      # USB Monitoring
      USBMonitoring = {
        Enabled              = var.protect_settings.enable_usb_monitoring
        AlertOnMount         = true
        BlockUnauthorised    = false
        WhitelistEnabled     = false
      }
      
      # Alert Configuration
      Alerts = {
        OnMalware            = var.protect_settings.alert_on_malware
        OnSuspicious         = var.protect_settings.alert_on_suspicious
        Threshold            = var.protect_settings.alert_threshold
        
        # Notification channels configured in Jamf Protect console
        EnableNotifications  = true
      }
    }]
  })
}

# Unified Logging Configuration Profile
resource "jamfpro_macos_configuration_profile" "unified_logging" {
  count = var.protect_settings.enable_unified_logs ? 1 : 0
  
  name        = "${local.protect_prefix}-Unified-Logging"
  description = "Jamf Protect unified logging configuration"
  category    = "Security"
  level       = "System"
  
  scope {
    all_computers = true
  }
  
  payloads = jsonencode({
    PayloadContent = [{
      PayloadType         = "com.jamf.protect.logging"
      PayloadVersion      = 1
      
      # Log collection settings
      LogSources = [
        "process",
        "network",
        "file",
        "authentication",
        "system"
      ]
      
      # Collection frequency
      CollectionInterval   = 300  # 5 minutes
      
      # Log forwarding
      ForwardToJamf       = true
      ForwardToSIEM       = false  # Configure if needed
      
      # Privacy settings
      ExcludePersonalData = true
      HashSensitiveData   = true
    }]
  })
}

# Analytic Configuration
# Note: Analytics are typically configured via Jamf Protect API
# This is a placeholder for when API integration is available

resource "null_resource" "protect_analytics" {
  triggers = {
    threat_level = var.protect_settings.threat_prevention_level
    config_hash  = md5(jsonencode(var.protect_settings))
  }
  
  provisioner "local-exec" {
    command = <<-EOT
      echo "Analytics configuration would be applied here via API"
      echo "Threat Level: ${var.protect_settings.threat_prevention_level}"
      echo "Environment: ${var.environment_name}"
    EOT
  }
}

# ============================================================================
# COMPUTER EXTENSION ATTRIBUTES (for Protect status)
# ============================================================================

# Extension Attribute: Jamf Protect Version
resource "jamfpro_computer_extension_attribute" "protect_version" {
  name               = "${local.protect_prefix}-Version"
  description        = "Installed Jamf Protect version"
  data_type          = "String"
  inventory_display  = "General"
  
  input_type {
    type = "script"
    script = <<-EOT
      #!/bin/zsh
      # Get Jamf Protect version
      if [ -f "/Applications/JamfProtect.app/Contents/Info.plist" ]; then
          /usr/bin/defaults read /Applications/JamfProtect.app/Contents/Info.plist CFBundleShortVersionString
      else
          echo "<result>Not Installed</result>"
      fi
    EOT
  }
}

# Extension Attribute: Threat Prevention Status
resource "jamfpro_computer_extension_attribute" "threat_status" {
  name               = "${local.protect_prefix}-Status"
  description        = "Jamf Protect threat prevention status"
  data_type          = "String"
  inventory_display  = "General"
  
  input_type {
    type = "script"
    script = <<-EOT
      #!/bin/zsh
      # Check if Jamf Protect is running
      if pgrep -x "JamfProtect" > /dev/null; then
          echo "<result>Active</result>"
      else
          echo "<result>Not Running</result>"
      fi
    EOT
  }
}

# ============================================================================
# SMART GROUPS (for Protect reporting)
# ============================================================================

# Computers without Jamf Protect
resource "jamfpro_computer_group" "no_protect" {
  name = "${local.protect_prefix}-Not-Installed"
  is_smart = true
  
  criteria {
    name         = jamfpro_computer_extension_attribute.protect_version.name
    priority     = 0
    and_or       = "and"
    search_type  = "is"
    value        = "Not Installed"
  }
}

# Computers with Jamf Protect not running
resource "jamfpro_computer_group" "protect_not_running" {
  name = "${local.protect_prefix}-Not-Running"
  is_smart = true
  
  criteria {
    name         = jamfpro_computer_extension_attribute.threat_status.name
    priority     = 0
    and_or       = "and"
    search_type  = "is"
    value        = "Not Running"
  }
}

# ============================================================================
# OUTPUTS
# ============================================================================

output "policies_count" {
  description = "Number of Protect policies deployed"
  value       = 1 + (var.protect_settings.enable_unified_logs ? 1 : 0)
}

output "protection_level" {
  description = "Configured protection level"
  value       = var.protect_settings.threat_prevention_level
}

output "monitoring_enabled" {
  description = "Monitoring features enabled"
  value = {
    network = var.protect_settings.enable_network_monitoring
    usb     = var.protect_settings.enable_usb_monitoring
    logs    = var.protect_settings.enable_unified_logs
  }
}
