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

variable "pro_settings" {
  description = "Jamf Pro configuration settings"
  type = object({
    enable_automatic_updates = bool
    requires_encrypted_disks = bool
    password_complexity      = string
    enable_remote_desktop    = optional(bool, false)
    enable_ssh_access        = optional(bool, false)
    filevault_enabled        = optional(bool, true)
    gatekeeper_enabled       = optional(bool, true)
    major_updates_delay_days = optional(number, 30)
    minor_updates_delay_days = optional(number, 7)
    self_service_branding = optional(object({
      enable_branding = bool
      icon_url       = string
      display_name   = string
    }), null)
  })
}

variable "common_scripts" {
  description = "Common scripts from parent module"
  type        = any
  default     = {}
}

variable "common_extension_attributes" {
  description = "Common extension attributes from parent module"
  type        = any
  default     = {}
}
