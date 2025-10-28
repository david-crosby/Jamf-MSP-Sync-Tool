# Jamf MSP Automation Platform

A comprehensive infrastructure-as-code solution for managing multiple Jamf Pro and Jamf Protect tenancies across an MSP environment with automated drift detection, testing workflows, and HaloPSA integration.

## Overview

This project provides a GitOps-based approach to managing Jamf tenancies, ensuring consistency across all client environments whilst maintaining proper change control and drift detection.

### Key Features

- **Infrastructure as Code**: Terraform-based management of Jamf Pro and Jamf Protect configurations
- **Multi-Tenancy Support**: Manage multiple client tenancies from a single repository
- **Test-Then-Deploy**: Changes are tested in a staging tenancy before rolling out to production
- **Drift Detection**: Automated detection and reporting of configuration drift
- **HaloPSA Integration**: Automatic ticket linking and updates via GitHub integration
- **Release Management**: Semantic versioning with release-please
- **Audit Trail**: Complete change history via Git

## Architecture

```
┌─────────────────┐
│   GitHub Repo   │
│  (Source of     │
│    Truth)       │
└────────┬────────┘
         │
         ├──────────────────┬──────────────────┬────────────────┐
         │                  │                  │                │
    ┌────▼─────┐      ┌────▼─────┐      ┌────▼─────┐    ┌────▼─────┐
    │  Test    │      │ Client 1 │      │ Client 2 │    │ Client N │
    │ Tenancy  │      │ Tenancy  │      │ Tenancy  │    │ Tenancy  │
    └──────────┘      └──────────┘      └──────────┘    └──────────┘
         │                  │                  │                │
         └──────────────────┴──────────────────┴────────────────┘
                              │
                         ┌────▼─────┐
                         │  Drift   │
                         │Detection │
                         └──────────┘
```

## Prerequisites

- macOS (primary development platform)
- GitHub account with Actions enabled
- Terraform >= 1.5.0
- Python >= 3.11
- `uv` (Python package manager)
- Jamf Pro tenancies with API access
- HaloPSA instance with API credentials

## Quick Start

### 1. Initial Setup

```zsh
# Clone the repository
git clone <repository-url>
cd jamf-msp-automation

# Install Python dependencies using uv
uv pip install -r requirements.txt

# Install Terraform
brew install terraform

# Install Terraform providers
cd terraform
terraform init
```

### 2. Configure Tenancies

Create environment-specific configuration files in `terraform/environments/`:

```zsh
cp terraform/environments/example.tfvars terraform/environments/test.tfvars
cp terraform/environments/example.tfvars terraform/environments/client1.tfvars
```

Edit each `.tfvars` file with the appropriate tenancy details.

### 3. Configure GitHub Secrets

Add the following secrets to your GitHub repository:

**Jamf Credentials:**
- `JAMF_TEST_URL`: Test tenancy URL
- `JAMF_TEST_CLIENT_ID`: Test tenancy OAuth client ID
- `JAMF_TEST_CLIENT_SECRET`: Test tenancy OAuth client secret
- `JAMF_CLIENT1_URL`, `JAMF_CLIENT1_CLIENT_ID`, `JAMF_CLIENT1_CLIENT_SECRET`
- (Repeat for each client tenancy)

**HaloPSA Credentials:**
- `HALOPSA_URL`: HaloPSA instance URL
- `HALOPSA_CLIENT_ID`: HaloPSA API client ID
- `HALOPSA_CLIENT_SECRET`: HaloPSA API client secret
- `HALOPSA_TENANT`: HaloPSA tenant identifier

**Terraform Cloud (optional):**
- `TF_API_TOKEN`: Terraform Cloud API token

### 4. Configure HaloPSA Integration

In your HaloPSA instance:
1. Navigate to Configuration → Integrations
2. Enable GitHub integration
3. Configure webhook URL: `https://your-halopsa-instance/github-webhook`
4. Note the webhook secret and add it to GitHub secrets as `HALOPSA_WEBHOOK_SECRET`

## Workflow

### Making Changes

1. **Create a Branch**: Create a feature branch from `main`
   ```zsh
   git checkout -b feature/update-security-policy
   ```

2. **Make Changes**: Edit Terraform configurations in `terraform/modules/`

3. **Create Pull Request**: Open a PR with a conventional commit message
   ```
   feat: Add new security compliance policy
   
   Implements stricter FileVault requirements
   Updates passcode complexity rules
   
   HaloPSA: #12345
   ```

4. **Automated Testing**: GitHub Actions will:
   - Validate Terraform syntax
   - Run `terraform plan` against test tenancy
   - Check for policy violations
   - Update HaloPSA ticket

5. **Review & Approve**: Team reviews changes in test environment

6. **Merge**: Upon approval, merge triggers:
   - Deployment to test tenancy
   - Smoke tests
   - Deployment to all client tenancies (sequential)
   - HaloPSA ticket update

### Drift Detection

Drift detection runs automatically every 6 hours and on-demand:

```zsh
# Manual drift check
python scripts/drift_detector.py --environment all

# Check specific tenancy
python scripts/drift_detector.py --environment client1
```

Drift reports are:
- Posted as GitHub Issues
- Sent to configured Slack/Teams channel
- Logged to HaloPSA as incidents

## Project Structure

```
jamf-msp-automation/
├── .github/
│   └── workflows/          # GitHub Actions workflows
│       ├── terraform-test.yml
│       ├── terraform-deploy.yml
│       ├── drift-detection.yml
│       └── release.yml
├── terraform/
│   ├── modules/            # Reusable Terraform modules
│   │   ├── jamf-pro/
│   │   ├── jamf-protect/
│   │   └── common/
│   ├── environments/       # Environment-specific configs
│   │   ├── test.tfvars
│   │   ├── client1.tfvars
│   │   └── client2.tfvars
│   ├── main.tf
│   ├── variables.tf
│   └── outputs.tf
├── scripts/                # Python automation scripts
│   ├── drift_detector.py
│   ├── halopsa_integration.py
│   └── deployment_manager.py
├── docs/                   # Additional documentation
│   ├── TERRAFORM_GUIDE.md
│   ├── TROUBLESHOOTING.md
│   └── RUNBOOK.md
├── tests/                  # Test configurations
├── requirements.txt        # Python dependencies (uv compatible)
└── README.md
```

## Terraform Modules

### Jamf Pro Module
Manages:
- Configuration profiles
- Policies
- Smart groups
- Extension attributes
- Scripts
- Patch management

### Jamf Protect Module
Manages:
- Threat prevention policies
- Analytic configurations
- Unified logging
- Action configurations

## GitHub Actions Workflows

### 1. Terraform Test (`.github/workflows/terraform-test.yml`)
**Trigger**: Pull requests to `main`
- Validates Terraform syntax
- Runs security scanning
- Plans changes against test environment
- Posts plan output to PR
- Updates HaloPSA ticket

### 2. Terraform Deploy (`.github/workflows/terraform-deploy.yml`)
**Trigger**: Merge to `main`
- Deploys to test environment
- Runs smoke tests
- Sequential deployment to client tenancies
- Rollback on failure
- Updates HaloPSA tickets

### 3. Drift Detection (`.github/workflows/drift-detection.yml`)
**Trigger**: Schedule (every 6 hours) or manual
- Detects configuration drift
- Creates GitHub issues for drift
- Sends notifications
- Logs to HaloPSA

### 4. Release (`.github/workflows/release.yml`)
**Trigger**: Merge to `main`
- Runs release-please
- Creates release notes
- Tags releases
- Updates changelog

## Configuration Management

### Tenancy Configuration

Each tenancy is defined in `terraform/environments/<name>.tfvars`:

```hcl
# Client identifier
environment_name = "client1"
jamf_url        = "https://client1.jamfcloud.com"

# Jamf Pro settings
jamf_pro_settings = {
  enable_automatic_updates = true
  requires_encrypted_disks = true
  password_complexity      = "high"
}

# Jamf Protect settings
jamf_protect_settings = {
  threat_prevention_level = "high"
  enable_unified_logs     = true
}
```

### Shared Configuration

Common settings are defined in `terraform/modules/common/` and inherited by all tenancies, ensuring consistency.

## Drift Detection

The drift detection system identifies three types of drift:

1. **Configuration Drift**: Changes made outside Terraform
2. **Policy Drift**: Policies that don't match the desired state
3. **Resource Drift**: Missing or extra resources

### Drift Response

When drift is detected:
1. GitHub Issue is created with drift details
2. HaloPSA incident is logged
3. Notifications sent to team
4. Automatic remediation (if enabled) or manual approval required

## HaloPSA Integration

### Ticket Linking

Link tickets in commit messages:
```
feat: Update security policy

HaloPSA: #12345
Resolves: #12346
```

### Automatic Updates

The integration automatically:
- Updates ticket status on PR creation
- Adds comments with deployment progress
- Closes tickets on successful deployment
- Reopens tickets if deployment fails

## Best Practises

1. **Always Test First**: All changes must pass through test tenancy
2. **Use Conventional Commits**: Enables automatic versioning
3. **Reference Tickets**: Always link HaloPSA tickets
4. **Review Drift**: Address drift within 24 hours
5. **Document Changes**: Update docs with significant changes
6. **Backup Before Deploy**: Automated backups before each deployment

## Troubleshooting

See [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) for common issues and solutions.

## Security

- All credentials stored in GitHub Secrets
- Terraform state stored in encrypted backend
- API tokens rotated every 90 days
- Audit logging enabled on all tenancies
- MFA required for GitHub repository

## Contributing

1. Create a feature branch
2. Make your changes
3. Write tests
4. Submit a pull request
5. Link HaloPSA ticket

## Support

For issues or questions:
- Create a GitHub issue
- Contact: bing@bing-bong.co.uk
- HaloPSA: Create a support ticket

## Warranty Disclaimer

**THIS PROJECT IS PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND.**

This software is provided as-is, without any express or implied warranty. In no event shall the authors or copyright holders be liable for any claim, damages, or other liability arising from the use of this software.

**Important Notes:**
- This is a reference implementation and should be thoroughly tested in your environment
- Always test changes in a non-production environment first
- Review all Terraform plans before applying
- Ensure you have appropriate backups before deployment
- The authors are not responsible for any data loss, service interruption, or security issues
- Jamf Pro and Jamf Protect are trademarks of Jamf Software, LLC
- This project is not officially affiliated with or endorsed by Jamf, HaloPSA, or any other third-party services

**Use at your own risk.** You are responsible for:
- Validating configurations for your specific requirements
- Testing all changes in non-production environments
- Maintaining appropriate backups and disaster recovery procedures
- Ensuring compliance with your organisation's policies and regulations
- Monitoring and maintaining the platform once deployed

## Licence

MIT Licence

Copyright (c) 2025 David Crosby

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicence, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for version history.
