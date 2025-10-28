# Troubleshooting Guide

## Common Issues and Solutions

### Authentication Failures

#### Issue: Terraform authentication fails
**Symptoms:**
```
Error: Unable to authenticate with Jamf Pro
```

**Solutions:**
1. Verify OAuth credentials are correct in GitHub Secrets
2. Ensure the OAuth client has appropriate permissions in Jamf Pro
3. Check the Jamf Pro instance URL is correct (include https://)
4. Verify the OAuth client hasn't expired

**Steps to fix:**
```zsh
# Test authentication manually
curl -X POST "https://your-instance.jamfcloud.com/api/oauth/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "client_id=YOUR_CLIENT_ID" \
  -d "client_secret=YOUR_CLIENT_SECRET" \
  -d "grant_type=client_credentials"
```

### Deployment Failures

#### Issue: Terraform apply fails midway
**Symptoms:**
```
Error: Error creating resource
```

**Solutions:**
1. Check the Terraform state for inconsistencies
2. Review the apply output for specific error messages
3. Verify resource doesn't already exist with a different configuration
4. Check Jamf Pro API rate limits

**Steps to fix:**
```zsh
# Refresh Terraform state
cd terraform
terraform refresh -var-file=environment.tfvars

# Check for state inconsistencies
terraform plan -var-file=environment.tfvars

# If resource exists, import it
terraform import jamfpro_policy.example /JSSResource/policies/id/123
```

#### Issue: Deployment hangs on approval
**Solution:**
Check GitHub Actions manual approval step. An approver must approve the deployment in the GitHub issue.

### Drift Detection Issues

#### Issue: Drift detector reports false positives
**Symptoms:**
```
Configuration drift detected but changes are expected
```

**Solutions:**
1. Update the naming convention in drift detector to recognise Terraform-managed resources
2. Add resources to Terraform management
3. Adjust drift detection sensitivity

**Steps to fix:**
```python
# Edit scripts/drift_detector.py
# Update the _is_terraform_managed() method to include your naming pattern
```

#### Issue: Drift detector fails to connect
**Solutions:**
1. Verify OAuth credentials
2. Check network connectivity to Jamf Pro
3. Ensure API endpoints are accessible

### HaloPSA Integration Issues

#### Issue: Tickets not being created/updated
**Symptoms:**
```
Error: Failed to create ticket: 401 Unauthorized
```

**Solutions:**
1. Verify HaloPSA credentials in GitHub Secrets
2. Check OAuth client permissions in HaloPSA
3. Ensure tenant identifier is correct
4. Verify API access is enabled

**Steps to fix:**
```zsh
# Test HaloPSA authentication
python scripts/halopsa_integration.py create-ticket \
  --subject "Test Ticket" \
  --description "Testing connectivity"
```

### GitHub Actions Workflow Failures

#### Issue: Workflow fails on uv installation
**Solution:**
```yaml
# Ensure uv is installed correctly in workflow
- name: Install uv
  run: |
    curl -LsSf https://astral.sh/uv/install.sh | sh
    echo "$HOME/.cargo/bin" >> $GITHUB_PATH
```

#### Issue: Secrets not being passed correctly
**Solution:**
```yaml
# For dynamic secret names, use format()
env:
  JAMF_URL: ${{ secrets[format('JAMF_{0}_URL', matrix.client)] }}
```

#### Issue: Matrix strategy not working
**Solution:**
Ensure client names in matrix match your secret naming convention:
```yaml
strategy:
  matrix:
    client: [client1, client2]  # Must match JAMF_CLIENT1_URL format
```

### Terraform State Issues

#### Issue: State lock error
**Symptoms:**
```
Error: Error acquiring the state lock
```

**Solutions:**
1. Wait for previous operation to complete
2. Force unlock if operation has failed (use with caution)

**Steps to fix:**
```zsh
# List state locks
terraform force-unlock LOCK_ID

# Only use if you're certain no other operation is running
```

#### Issue: State drift from manual changes
**Solution:**
```zsh
# Import manually created resources
terraform import [resource_type].[resource_name] [resource_id]

# Or refresh state
terraform refresh -var-file=environment.tfvars
```

## Debugging Tips

### Enable Terraform Debug Logging
```zsh
export TF_LOG=DEBUG
export TF_LOG_PATH=./terraform-debug.log
terraform apply -var-file=environment.tfvars
```

### Enable Jamf API Debug Logging
In Terraform provider configuration:
```hcl
provider "jamfpro" {
  log_level = "debug"
  log_output_format = "json"
}
```

### Test Python Scripts Locally
```zsh
# Set up virtual environment
uv venv
source .venv/bin/activate

# Install dependencies
uv pip install -r requirements.txt

# Run scripts with debug output
python -v scripts/drift_detector.py --environment test
```

### Check GitHub Actions Logs
1. Navigate to Actions tab in GitHub
2. Select the failed workflow run
3. Expand the failed step
4. Download logs for detailed analysis

## Getting Help

### Internal Support
- Create a GitHub issue with the `bug` label
- Tag relevant team members
- Include error messages and logs

### External Resources
- [Jamf Pro API Documentation](https://developer.jamf.com/)
- [Terraform Jamf Provider Documentation](https://registry.terraform.io/providers/deploymenttheory/jamfpro/)
- [HaloPSA API Documentation](https://halo.psa/)

### Emergency Contacts
- Primary: bing@bing-bong.co.uk
- Escalation: Create high-priority HaloPSA ticket

## Prevention

### Best Practises to Avoid Issues
1. Always test changes in test environment first
2. Review Terraform plans carefully before applying
3. Keep OAuth credentials rotated (90-day rotation)
4. Monitor drift detection reports daily
5. Maintain up-to-date documentation
6. Regular backup verification
7. Use conventional commits for clear history

### Pre-Deployment Checklist
- [ ] Terraform plan reviewed
- [ ] All tests passing in test environment
- [ ] Backup created
- [ ] Approval obtained
- [ ] Maintenance window scheduled
- [ ] Rollback plan ready
- [ ] Team notified

### Post-Deployment Checklist
- [ ] Smoke tests passed
- [ ] Drift detection clean
- [ ] HaloPSA ticket updated
- [ ] Documentation updated
- [ ] Monitoring alerts reviewed
- [ ] Backup verified
