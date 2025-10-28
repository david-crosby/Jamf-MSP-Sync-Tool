# Terraform Guide for Jamf MSP Automation

## Overview

This guide provides detailed information on working with Terraform in the Jamf MSP Automation platform.

## Project Structure

```
terraform/
├── main.tf                 # Main Terraform configuration
├── variables.tf            # Input variables
├── outputs.tf              # Output values
├── modules/
│   ├── common/            # Shared resources
│   │   ├── main.tf
│   │   └── variables.tf
│   ├── jamf-pro/          # Jamf Pro resources
│   │   ├── main.tf
│   │   └── variables.tf
│   └── jamf-protect/      # Jamf Protect resources
│       ├── main.tf
│       └── variables.tf
└── environments/          # Environment-specific configs
    ├── example.tfvars
    ├── test.tfvars
    ├── client1.tfvars
    └── client2.tfvars
```

## Getting Started

### Installing Terraform

On macOS:
```zsh
brew install terraform

# Verify installation
terraform version
```

### Initialising Terraform

```zsh
cd terraform
terraform init
```

This will:
- Download required providers
- Set up the backend
- Initialise modules

## Working with Environments

### Environment Configuration Files

Each environment has a `.tfvars` file in `terraform/environments/`:

```hcl
# client1.tfvars
environment_name = "client1"
client_name      = "ACME Corporation"
jamf_url         = "https://acme.jamfcloud.com"

jamf_pro_settings = {
  enable_automatic_updates = true
  requires_encrypted_disks = true
  password_complexity      = "high"
  filevault_enabled        = true
  # ... more settings
}

jamf_protect_settings = {
  threat_prevention_level = "high"
  enable_unified_logs     = true
  # ... more settings
}
```

### Planning Changes

Always plan before applying:

```zsh
cd terraform

# Plan for specific environment
terraform plan -var-file=environments/client1.tfvars

# Save plan for review
terraform plan -var-file=environments/client1.tfvars -out=client1.tfplan

# Review saved plan
terraform show client1.tfplan
```

### Applying Changes

```zsh
# Apply saved plan
terraform apply client1.tfplan

# Or apply directly (requires confirmation)
terraform apply -var-file=environments/client1.tfvars
```

### Destroying Resources

**⚠️ Use with extreme caution!**

```zsh
# Preview what would be destroyed
terraform plan -destroy -var-file=environments/client1.tfvars

# Destroy specific resources
terraform destroy -target=jamfpro_policy.example -var-file=environments/client1.tfvars

# Destroy all resources (requires confirmation)
terraform destroy -var-file=environments/client1.tfvars
```

## Managing State

### State Backends

The project supports multiple backend options:

#### Local Backend (Development)
```hcl
# No backend block needed
# State stored in terraform.tfstate file
```

#### S3 Backend (Recommended)
```hcl
terraform {
  backend "s3" {
    bucket         = "jamf-msp-terraform-state"
    key            = "terraform.tfstate"
    region         = "eu-west-2"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}
```

#### Terraform Cloud
```hcl
terraform {
  cloud {
    organisation = "your-org"
    workspaces {
      name = "jamf-msp-automation"
    }
  }
}
```

### State Operations

```zsh
# List resources in state
terraform state list

# Show specific resource
terraform state show jamfpro_policy.inventory_update

# Move resource to different name
terraform state mv jamfpro_policy.old jamfpro_policy.new

# Remove resource from state (doesn't delete actual resource)
terraform state rm jamfpro_policy.example

# Import existing resource
terraform import jamfpro_policy.example /JSSResource/policies/id/123
```

### State Recovery

If state becomes corrupted:

```zsh
# Restore from backup
cp terraform.tfstate.backup terraform.tfstate

# Refresh from actual infrastructure
terraform refresh -var-file=environments/client1.tfvars
```

## Module Development

### Creating a New Module

```zsh
mkdir -p terraform/modules/my-module
cd terraform/modules/my-module
```

Create `main.tf`:
```hcl
terraform {
  required_providers {
    jamfpro = {
      source  = "deploymenttheory/jamfpro"
      version = "~> 0.1.0"
    }
  }
}

resource "jamfpro_policy" "example" {
  name    = "${var.naming_prefix}-my-policy"
  enabled = true
  # ... more configuration
}
```

Create `variables.tf`:
```hcl
variable "naming_prefix" {
  description = "Prefix for resource naming"
  type        = string
}

variable "custom_settings" {
  description = "Custom module settings"
  type = object({
    setting1 = string
    setting2 = bool
  })
}
```

Create `outputs.tf`:
```hcl
output "policy_id" {
  description = "ID of created policy"
  value       = jamfpro_policy.example.id
}
```

### Using the Module

In `main.tf`:
```hcl
module "my_module" {
  source = "./modules/my-module"
  
  naming_prefix = local.naming_prefix
  
  custom_settings = {
    setting1 = "value"
    setting2 = true
  }
}
```

## Working with Providers

### Jamf Pro Provider

Documentation: https://registry.terraform.io/providers/deploymenttheory/jamfpro/

#### Authentication

```hcl
provider "jamfpro" {
  instance_name = var.jamf_url
  client_id     = var.jamf_client_id
  client_secret = var.jamf_client_secret
}
```

#### Available Resources

- `jamfpro_macos_configuration_profile`
- `jamfpro_policy`
- `jamfpro_computer_group`
- `jamfpro_script`
- `jamfpro_computer_extension_attribute`
- Many more...

#### Example Configuration Profile

```hcl
resource "jamfpro_macos_configuration_profile" "example" {
  name        = "Example Profile"
  description = "Example configuration"
  category    = "Security"
  level       = "System"
  
  scope {
    all_computers = true
  }
  
  payloads = jsonencode({
    PayloadContent = [{
      PayloadType    = "com.apple.security"
      PayloadVersion = 1
      # ... payload configuration
    }]
  })
}
```

## Best Practises

### Naming Conventions

Use consistent naming:
```hcl
resource "jamfpro_policy" "inventory_update" {
  name = "${var.naming_prefix}-policy-Inventory-Update"
  # ...
}
```

### Tagging Resources

Add metadata:
```hcl
resource "jamfpro_policy" "example" {
  name = "Policy Name"
  
  # Include management metadata in notes
  notes = jsonencode({
    managed_by  = "terraform"
    environment = var.environment_name
    last_update = timestamp()
  })
}
```

### Using Locals

Organise common values:
```hcl
locals {
  common_tags = {
    managed_by  = "terraform"
    repository  = "jamf-msp-automation"
    environment = var.environment_name
  }
  
  naming_prefix = "${var.environment_name}-${var.client_name}"
  
  security_policies = {
    password_length = 12
    filevault      = true
    gatekeeper     = true
  }
}
```

### Conditional Resources

Create resources conditionally:
```hcl
resource "jamfpro_macos_configuration_profile" "filevault" {
  count = var.pro_settings.filevault_enabled ? 1 : 0
  
  name = "FileVault Configuration"
  # ...
}
```

### Dynamic Blocks

Use for repeated configurations:
```hcl
resource "jamfpro_policy" "example" {
  name = "Example Policy"
  
  dynamic "package" {
    for_each = var.packages
    content {
      name   = package.value.name
      action = package.value.action
    }
  }
}
```

## Testing

### Validation

```zsh
# Format code
terraform fmt -recursive

# Validate configuration
terraform validate

# Check for issues
terraform plan -var-file=environments/test.tfvars
```

### Security Scanning

```zsh
# Install tfsec
brew install tfsec

# Scan for security issues
tfsec .

# Install checkov
pip install checkov

# Run checkov
checkov -d .
```

## Troubleshooting

### Common Errors

#### Provider Authentication Failed
```
Error: Unable to authenticate
```
**Solution:** Verify OAuth credentials are correct and have proper permissions.

#### Resource Already Exists
```
Error: resource already exists
```
**Solution:** Import the existing resource:
```zsh
terraform import [resource_type].[name] [id]
```

#### State Lock Error
```
Error: Error acquiring the state lock
```
**Solution:** Wait for other operations to complete or force unlock:
```zsh
terraform force-unlock [LOCK_ID]
```

### Debug Mode

Enable debug logging:
```zsh
export TF_LOG=DEBUG
export TF_LOG_PATH=./terraform.log
terraform apply -var-file=environments/test.tfvars
```

## Advanced Topics

### Workspaces

For managing multiple environments:
```zsh
# Create workspace
terraform workspace new client1

# Switch workspace
terraform workspace select client1

# List workspaces
terraform workspace list
```

### Remote Execution

Using Terraform Cloud for remote runs:
```hcl
terraform {
  cloud {
    organisation = "your-org"
    
    workspaces {
      tags = ["jamf", "production"]
    }
  }
}
```

### Custom Providers

If you need to extend functionality:
```zsh
# Create provider directory
mkdir -p ~/.terraform.d/plugins/local/custom/jamfpro/0.1.0/darwin_arm64

# Place custom provider binary
cp custom-provider ~/.terraform.d/plugins/local/custom/jamfpro/0.1.0/darwin_arm64/
```

## Resources

### Documentation
- [Terraform Documentation](https://www.terraform.io/docs)
- [Jamf Pro Provider](https://registry.terraform.io/providers/deploymenttheory/jamfpro/)
- [Jamf Pro API](https://developer.jamf.com/)

### Community
- [Terraform Community Forum](https://discuss.hashicorp.com/)
- [MacAdmins Slack](https://macadmins.org/)
- [Jamf Nation](https://community.jamf.com/)

### Tools
- [Terraform Visual](https://github.com/hieven/terraform-visual)
- [Terraform Docs](https://terraform-docs.io/)
- [Infracost](https://www.infracost.io/)
