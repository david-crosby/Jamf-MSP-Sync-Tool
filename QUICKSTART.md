# Quick Start Guide - Jamf MSP Automation

## 🚀 Get Started in 15 Minutes

### Prerequisites Check
- [ ] macOS system
- [ ] GitHub account with Actions enabled
- [ ] Jamf Pro tenancy with admin access
- [ ] HaloPSA account with API access

### Step 1: Initial Setup (5 minutes)

```zsh
# Clone the repository
git clone <your-repo-url>
cd jamf-msp-automation

# Install Terraform
brew install terraform

# Install uv for Python
curl -LsSf https://astral.sh/uv/install.sh | sh

# Install Python dependencies
uv pip install -r requirements.txt
```

### Step 2: Configure Your First Environment (5 minutes)

```zsh
# Copy the example configuration
cp terraform/environments/example.tfvars terraform/environments/test.tfvars

# Edit with your details
vim terraform/environments/test.tfvars
```

Update these values:
- `environment_name`: "test"
- `client_name`: Your organisation name
- `jamf_url`: Your Jamf Pro URL
- Adjust security settings as needed

### Step 3: Set Up GitHub Secrets (3 minutes)

In your GitHub repository, add these secrets:

**Jamf Credentials:**
- `JAMF_TEST_URL`: https://your-instance.jamfcloud.com
- `JAMF_TEST_CLIENT_ID`: Your OAuth client ID
- `JAMF_TEST_CLIENT_SECRET`: Your OAuth client secret

**HaloPSA Credentials:**
- `HALOPSA_URL`: https://your-instance.haloitsm.com
- `HALOPSA_CLIENT_ID`: Your API client ID
- `HALOPSA_CLIENT_SECRET`: Your API client secret
- `HALOPSA_TENANT`: Your tenant identifier

### Step 4: Test Locally (2 minutes)

```zsh
cd terraform

# Initialize Terraform
terraform init

# Test configuration
export JAMF_CLIENT_ID="your-client-id"
export JAMF_CLIENT_SECRET="your-client-secret"

terraform plan -var-file=environments/test.tfvars
```

### Step 5: Make Your First Change

```zsh
# Create a feature branch
git checkout -b feat/initial-setup

# Commit your changes
git add terraform/environments/test.tfvars
git commit -m "feat: Add test environment configuration

Initial configuration for test tenancy.

HaloPSA: #12345"

# Push and create PR
git push origin feat/initial-setup
```

### What Happens Next?

1. GitHub Actions will automatically:
   - ✅ Validate your Terraform
   - ✅ Run security scans
   - ✅ Plan changes against test environment
   - ✅ Post results to your PR
   - ✅ Update your HaloPSA ticket

2. Once approved and merged:
   - 🚀 Deploys to test environment
   - 🧪 Runs smoke tests
   - 📊 Creates drift detection schedule

## Next Steps

### Add More Client Tenancies

```zsh
# Copy configuration for each client
cp terraform/environments/test.tfvars terraform/environments/client1.tfvars

# Update the deployment workflow
# Add client1 to the matrix in .github/workflows/terraform-deploy.yml
```

### Set Up Notifications

Configure Slack or Teams webhooks in your environment variables:
```zsh
# Add to GitHub Secrets
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/YOUR/WEBHOOK/URL
```

### Enable Drift Detection

Drift detection runs automatically every 6 hours. To run manually:

```zsh
python scripts/drift_detector.py \
  --environment test \
  --jamf-url "https://test.jamfcloud.com" \
  --client-id "your-id" \
  --client-secret "your-secret"
```

## Common First Tasks

### 1. Customise Security Policies

Edit `terraform/modules/jamf-pro/main.tf`:
- Adjust FileVault settings
- Configure passcode requirements
- Update Gatekeeper rules

### 2. Add Custom Scripts

Create scripts in `terraform/modules/common/main.tf`:
```hcl
resource "jamfpro_script" "my_script" {
  name     = "${var.naming_prefix}-my-script"
  script_contents = <<-EOT
    #!/bin/zsh
    # Your script here
  EOT
  category = "Custom"
}
```

### 3. Configure Self Service

Update self service branding in your `.tfvars`:
```hcl
self_service_branding = {
  enable_branding = true
  icon_url       = "https://your-domain.com/logo.png"
  display_name   = "IT Self Service Portal"
}
```

## Troubleshooting

### Authentication Fails
```zsh
# Test Jamf authentication
curl -X POST "https://your-instance.jamfcloud.com/api/oauth/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "client_id=YOUR_ID" \
  -d "client_secret=YOUR_SECRET" \
  -d "grant_type=client_credentials"
```

### Terraform Errors
```zsh
# Enable debug logging
export TF_LOG=DEBUG
terraform plan -var-file=environments/test.tfvars
```

### HaloPSA Integration Issues
```zsh
# Test HaloPSA connection
python scripts/halopsa_integration.py create-ticket \
  --subject "Test" \
  --description "Testing connection"
```

## Resources

- 📚 [Full README](README.md)
- 🔧 [Terraform Guide](docs/TERRAFORM_GUIDE.md)
- 📖 [Runbook](docs/RUNBOOK.md)
- 🐛 [Troubleshooting](docs/TROUBLESHOOTING.md)

## Getting Help

- **Email**: bing@bing-bong.co.uk
- **Create Issue**: Use GitHub Issues for bugs/questions
- **HaloPSA**: Create a support ticket for urgent issues

## Success Checklist

After completing this guide, you should have:

- [x] Project set up locally
- [x] Test environment configured
- [x] GitHub Actions running
- [x] First PR created
- [x] Drift detection scheduled
- [x] HaloPSA integration working

🎉 **Congratulations!** You're now ready to manage Jamf at scale!
