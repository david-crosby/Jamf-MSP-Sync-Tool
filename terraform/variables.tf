variable "environment_name" {
  description = "Environment identifier (test, client1, client2, etc.)"
  type        = string
  
  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.environment_name))
    error_message = "Environment name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "client_name" {
  description = "Client organisation name"
  type        = string
}

variable "jamf_url" {
  description = "Jamf Pro instance URL (e.g., https://client.jamfcloud.com)"
  type        = string
  
  validation {
    condition     = can(regex("^https://.*", var.jamf_url))
    error_message = "Jamf URL must start with https://."
  }
}

variable "jamf_client_id" {
  description = "Jamf Pro OAuth client ID"
  type        = string
  sensitive   = true
}

variable "jamf_client_secret" {
  description = "Jamf Pro OAuth client secret"
  type        = string
  sensitive   = true
}

variable "jamf_pro_settings" {
  description = "Jamf Pro configuration settings"
  type = object({
    enable_automatic_updates = bool
    requires_encrypted_disks = bool
    password_complexity      = string
    
    # Additional settings
    enable_remote_desktop    = optional(bool, false)
    enable_ssh_access        = optional(bool, false)
    filevault_enabled        = optional(bool, true)
    gatekeeper_enabled       = optional(bool, true)
    
    # Update settings
    major_updates_delay_days = optional(number, 30)
    minor_updates_delay_days = optional(number, 7)
    
    # Self Service settings
    self_service_branding = optional(object({
      enable_branding = bool
      icon_url       = string
      display_name   = string
    }), null)
  })
  
  validation {
    condition     = contains(["low", "medium", "high"], var.jamf_pro_settings.password_complexity)
    error_message = "Password complexity must be 'low', 'medium', or 'high'."
  }
}

variable "jamf_protect_settings" {
  description = "Jamf Protect configuration settings"
  type = object({
    threat_prevention_level = string
    enable_unified_logs     = bool
    
    # Additional settings
    enable_network_monitoring = optional(bool, true)
    enable_usb_monitoring    = optional(bool, true)
    
    # Alert settings
    alert_on_malware         = optional(bool, true)
    alert_on_suspicious      = optional(bool, true)
    alert_threshold          = optional(string, "medium")
    
    # Action settings
    quarantine_malware       = optional(bool, true)
    block_suspicious_apps    = optional(bool, false)
  })
  
  validation {
    condition     = contains(["low", "medium", "high"], var.jamf_protect_settings.threat_prevention_level)
    error_message = "Threat prevention level must be 'low', 'medium', or 'high'."
  }
}

variable "enable_drift_remediation" {
  description = "Automatically remediate detected drift"
  type        = bool
  default     = false
}

variable "notification_channels" {
  description = "Notification channels for alerts"
  type = object({
    slack_webhook_url   = optional(string)
    teams_webhook_url   = optional(string)
    email_addresses     = optional(list(string), [])
  })
  default = {}
}

variable "backup_before_apply" {
  description = "Create backup before applying changes"
  type        = bool
  default     = true
}

variable "deployment_window" {
  description = "Deployment window configuration"
  type = object({
    enabled    = bool
    start_hour = number
    end_hour   = number
    timezone   = string
  })
  default = {
    enabled    = false
    start_hour = 22
    end_hour   = 6
    timezone   = "Europe/London"
  }
}

variable "tags" {
  description = "Additional tags to apply to resources"
  type        = map(string)
  default     = {}
}
