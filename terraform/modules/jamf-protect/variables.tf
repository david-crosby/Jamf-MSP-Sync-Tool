variable "environment_name" {
  description = "Environment identifier"
  type        = string
}

variable "client_name" {
  description = "Client organisation name"
  type        = string
}

variable "naming_prefix" {
  description = "Prefix for resource naming"
  type        = string
}

variable "protect_settings" {
  description = "Jamf Protect configuration settings"
  type = object({
    threat_prevention_level   = string
    enable_unified_logs       = bool
    enable_network_monitoring = optional(bool, true)
    enable_usb_monitoring     = optional(bool, true)
    alert_on_malware          = optional(bool, true)
    alert_on_suspicious       = optional(bool, true)
    alert_threshold           = optional(string, "medium")
    quarantine_malware        = optional(bool, true)
    block_suspicious_apps     = optional(bool, false)
  })
}
