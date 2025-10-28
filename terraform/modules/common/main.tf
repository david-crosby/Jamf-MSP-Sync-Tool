# Common Module - Shared Resources
# Contains scripts, extension attributes, and configurations shared across all tenancies

terraform {
  required_providers {
    jamfpro = {
      source  = "deploymenttheory/jamfpro"
      version = "~> 0.1.0"
    }
  }
}

# ============================================================================
# COMMON SCRIPTS
# ============================================================================

# Script: Collect System Information
resource "jamfpro_script" "system_info" {
  name     = "${var.naming_prefix}-system-info"
  script_contents = <<-EOT
    #!/bin/zsh
    
    # System Information Collection Script
    # Collects comprehensive system information for inventory
    
    set -euo pipefail
    
    echo "=== System Information ==="
    echo "Hostname: $(hostname)"
    echo "Serial: $(system_profiler SPHardwareDataType | awk '/Serial/ {print $4}')"
    echo "Model: $(sysctl -n hw.model)"
    echo "OS Version: $(sw_vers -productVersion)"
    echo "Uptime: $(uptime)"
    
    echo -e "\n=== Disk Information ==="
    df -h /
    
    echo -e "\n=== Memory Information ==="
    vm_stat | perl -ne '/page size of (\d+)/ and $size=$1; /Pages\s+([^:]+)[^\d]+(\d+)/ and printf("%-16s % 16.2f MB\n", "$1:", $2 * $size / 1048576);'
    
    echo -e "\n=== FileVault Status ==="
    fdesetup status
    
    echo -e "\n=== Gatekeeper Status ==="
    spctl --status
    
    exit 0
  EOT
  
  category = "Inventory"
  info     = "Collects comprehensive system information"
  notes    = "Managed by Terraform - Common Module"
  os_requirements = "macOS"
  priority = "After"
}

# Script: Security Audit
resource "jamfpro_script" "security_audit" {
  name     = "${var.naming_prefix}-security-audit"
  script_contents = <<-EOT
    #!/bin/zsh
    
    # Security Audit Script
    # Performs basic security checks and reports issues
    
    set -euo pipefail
    
    ISSUES=0
    
    echo "=== Security Audit ==="
    echo "Date: $(date)"
    echo ""
    
    # Check FileVault
    echo "Checking FileVault..."
    if fdesetup status | grep -q "FileVault is On"; then
        echo "✅ FileVault is enabled"
    else
        echo "❌ FileVault is NOT enabled"
        ((ISSUES++))
    fi
    
    # Check Gatekeeper
    echo -e "\nChecking Gatekeeper..."
    if spctl --status | grep -q "assessments enabled"; then
        echo "✅ Gatekeeper is enabled"
    else
        echo "❌ Gatekeeper is NOT enabled"
        ((ISSUES++))
    fi
    
    # Check Firewall
    echo -e "\nChecking Firewall..."
    if /usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate | grep -q "enabled"; then
        echo "✅ Firewall is enabled"
    else
        echo "⚠️  Firewall is NOT enabled"
        ((ISSUES++))
    fi
    
    # Check for OS updates
    echo -e "\nChecking for OS updates..."
    UPDATES=$(softwareupdate -l 2>&1)
    if echo "$UPDATES" | grep -q "No new software available"; then
        echo "✅ System is up to date"
    else
        echo "⚠️  Updates available"
        echo "$UPDATES"
    fi
    
    echo -e "\n=== Audit Summary ==="
    echo "Issues found: $ISSUES"
    
    exit 0
  EOT
  
  category = "Security"
  info     = "Performs comprehensive security audit"
  notes    = "Managed by Terraform - Common Module"
  os_requirements = "macOS"
  priority = "After"
}

# Script: Enforce Security Baseline
resource "jamfpro_script" "enforce_baseline" {
  name     = "${var.naming_prefix}-enforce-baseline"
  script_contents = <<-EOT
    #!/bin/zsh
    
    # Enforce Security Baseline Script
    # Ensures minimum security settings are configured
    
    set -euo pipefail
    
    LOG="/var/log/jamf-baseline.log"
    
    log_message() {
        echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG"
    }
    
    log_message "=== Starting Security Baseline Enforcement ==="
    
    # Enable Firewall
    log_message "Enabling Firewall..."
    /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on
    
    # Enable Stealth Mode
    log_message "Enabling Stealth Mode..."
    /usr/libexec/ApplicationFirewall/socketfilterfw --setstealthmode on
    
    # Disable Remote Apple Events
    log_message "Disabling Remote Apple Events..."
    systemsetup -setremoteappleevents off 2>/dev/null || true
    
    # Disable Internet Sharing
    log_message "Disabling Internet Sharing..."
    defaults write /Library/Preferences/SystemConfiguration/com.apple.nat NAT -dict Enabled -int 0
    
    # Require password after sleep
    log_message "Requiring password after sleep..."
    sysadminctl -screenLock immediate -password - || true
    
    # Set screen saver timeout
    log_message "Setting screen saver timeout..."
    defaults -currentHost write com.apple.screensaver idleTime 600
    
    log_message "=== Baseline Enforcement Complete ==="
    
    exit 0
  EOT
  
  category = "Security"
  info     = "Enforces minimum security baseline"
  notes    = "Managed by Terraform - Common Module"
  os_requirements = "macOS"
  priority = "After"
}

# ============================================================================
# COMMON EXTENSION ATTRIBUTES
# ============================================================================

# Extension Attribute: Last Boot Time
resource "jamfpro_computer_extension_attribute" "last_boot" {
  name               = "${var.naming_prefix}-Last-Boot"
  description        = "Last system boot time"
  data_type          = "String"
  inventory_display  = "General"
  
  input_type {
    type = "script"
    script = <<-EOT
      #!/bin/zsh
      uptime | awk '{print $3, $4}' | sed 's/,//'
    EOT
  }
}

# Extension Attribute: Disk Encryption Status
resource "jamfpro_computer_extension_attribute" "disk_encryption" {
  name               = "${var.naming_prefix}-Disk-Encryption"
  description        = "FileVault encryption status"
  data_type          = "String"
  inventory_display  = "General"
  
  input_type {
    type = "script"
    script = <<-EOT
      #!/bin/zsh
      if fdesetup status | grep -q "FileVault is On"; then
          echo "<r>Encrypted</r>"
      else
          echo "<r>Not Encrypted</r>"
      fi
    EOT
  }
}

# Extension Attribute: Firewall Status
resource "jamfpro_computer_extension_attribute" "firewall_status" {
  name               = "${var.naming_prefix}-Firewall-Status"
  description        = "System firewall status"
  data_type          = "String"
  inventory_display  = "General"
  
  input_type {
    type = "script"
    script = <<-EOT
      #!/bin/zsh
      if /usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate | grep -q "enabled"; then
          echo "<r>Enabled</r>"
      else
          echo "<r>Disabled</r>"
      fi
    EOT
  }
}

# Extension Attribute: Available Disk Space Percentage
resource "jamfpro_computer_extension_attribute" "disk_space_pct" {
  name               = "${var.naming_prefix}-Disk-Space-Percent"
  description        = "Available disk space as percentage"
  data_type          = "String"
  inventory_display  = "General"
  
  input_type {
    type = "script"
    script = <<-EOT
      #!/bin/zsh
      df -h / | awk 'NR==2 {print $5}'
    EOT
  }
}

# ============================================================================
# OUTPUTS
# ============================================================================

output "scripts" {
  description = "Common scripts created"
  value = {
    system_info      = jamfpro_script.system_info.id
    security_audit   = jamfpro_script.security_audit.id
    enforce_baseline = jamfpro_script.enforce_baseline.id
  }
}

output "extension_attributes" {
  description = "Common extension attributes created"
  value = {
    last_boot        = jamfpro_computer_extension_attribute.last_boot.id
    disk_encryption  = jamfpro_computer_extension_attribute.disk_encryption.id
    firewall_status  = jamfpro_computer_extension_attribute.firewall_status.id
    disk_space_pct   = jamfpro_computer_extension_attribute.disk_space_pct.id
  }
}
