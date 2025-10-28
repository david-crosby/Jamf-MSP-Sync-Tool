# Operational Runbook

## Daily Operations

### Morning Checks (10 minutes)
1. **Review Drift Reports**
   - Check GitHub Issues for new drift detection alerts
   - Review overnight drift detection workflow runs
   - Action: Address any high/critical severity drift

2. **Check Failed Workflows**
   - Review failed GitHub Actions in last 24 hours
   - Action: Investigate and resolve failures

3. **HaloPSA Ticket Review**
   - Check for new automation-generated tickets
   - Review ticket status and prioritise
   - Action: Respond to urgent tickets

### Weekly Operations

#### Monday: Planning Week
1. Review upcoming changes from PRs
2. Schedule deployment windows
3. Coordinate with client stakeholders
4. Update documentation if needed

#### Wednesday: Drift Remediation
1. Review accumulated drift from the week
2. Create Terraform PRs to address drift
3. Test remediation in test environment
4. Schedule production remediation

#### Friday: Maintenance
1. Rotate OAuth credentials (if due)
2. Review and clean up old backups
3. Update client tenancy configurations if needed
4. Generate weekly report

## Change Management Procedures

### Making Configuration Changes

#### 1. Create Feature Branch
```zsh
git checkout main
git pull origin main
git checkout -b feature/descriptive-name
```

#### 2. Make Changes
```zsh
# Edit Terraform configurations
vim terraform/modules/jamf-pro/main.tf

# Validate syntax
cd terraform
terraform fmt -recursive
terraform validate
```

#### 3. Test Locally (Optional)
```zsh
# Plan against test environment
terraform plan -var-file=environments/test.tfvars
```

#### 4. Commit with Conventional Commits
```zsh
git add .
git commit -m "feat: Add new security policy for screen lock

Implements screen lock requirement after 10 minutes of inactivity.
Applies to all macOS devices.

HaloPSA: #12345"
```

#### 5. Push and Create PR
```zsh
git push origin feature/descriptive-name
# Create PR on GitHub with HaloPSA ticket reference
```

#### 6. Wait for Automated Tests
- Terraform validation
- Security scanning
- Test environment planning
- Policy compliance checks

#### 7. Review and Approve
- Review Terraform plan output
- Get peer review approval
- Verify HaloPSA ticket is linked
- Merge when approved

#### 8. Monitor Deployment
- Watch deployment workflow
- Verify test environment deployment
- Approve production deployment when ready
- Monitor smoke tests

### Emergency Changes

For urgent security or compliance issues:

1. **Notify Team**
   ```
   Create high-priority HaloPSA ticket
   Notify via Slack/Teams
   ```

2. **Follow Expedited Process**
   - Create PR with `[URGENT]` prefix
   - Get immediate review
   - Deploy to test only initially
   - Fast-track to production if critical

3. **Document Post-Deployment**
   - Update runbook if process changes
   - Create incident report
   - Review what went well/poorly

## Drift Response Procedures

### When Drift is Detected

#### Step 1: Assess Severity
- **Low**: Single unmanaged resource, no security impact
- **Medium**: Multiple resources or minor security concern
- **High**: Security configuration changes
- **Critical**: Compliance violation or major security issue

#### Step 2: Investigate
```zsh
# Run detailed drift check
python scripts/drift_detector.py \
  --environment [environment] \
  --jamf-url [url] \
  --client-id [id] \
  --client-secret [secret] \
  --output-format text
```

#### Step 3: Determine Cause
- Authorised manual change?
- Configuration error?
- Security incident?
- User error?

#### Step 4: Remediate

**If unauthorised:**
```zsh
# Option A: Terraform will correct on next run
# Wait for next scheduled deployment

# Option B: Immediate remediation
terraform apply -var-file=environments/[env].tfvars
```

**If authorised:**
```zsh
# Import into Terraform
cd terraform
terraform import [resource_type].[name] [id]

# Update configuration
vim modules/jamf-pro/main.tf

# Create PR with changes
git checkout -b fix/import-manual-changes
git add .
git commit -m "fix: Import manually created resources"
git push origin fix/import-manual-changes
```

#### Step 5: Document
- Update HaloPSA ticket with resolution
- Close drift detection GitHub issue
- Update documentation if needed

## Incident Response

### Deployment Failure

#### Immediate Actions
1. **Stop Further Deployments**
   ```
   Cancel any pending workflow runs
   ```

2. **Assess Impact**
   ```
   Which environment(s) affected?
   What failed?
   Are devices impacted?
   ```

3. **Create Incident Ticket**
   ```zsh
   python scripts/halopsa_integration.py create-ticket \
     --subject "INCIDENT: Deployment Failure - [Environment]" \
     --description "Deployment failed at [time]. Impact: [details]" \
     --priority Critical
   ```

4. **Notify Stakeholders**
   - Team via Slack/Teams
   - Affected clients if production impacted
   - Management if major issue

#### Investigation
1. Review GitHub Actions logs
2. Check Terraform state
3. Verify Jamf Pro API status
4. Review recent changes

#### Resolution Options

**Option 1: Rollback (Preferred)**
```zsh
python scripts/deployment_manager.py rollback \
  --environment [environment] \
  --jamf-url [url] \
  --client-id [id] \
  --client-secret [secret]
```

**Option 2: Fix Forward**
```zsh
# If rollback not possible, fix the issue
# Create emergency PR
# Fast-track through approval
# Deploy fix
```

**Option 3: Manual Intervention**
```
1. Log into Jamf Pro console
2. Manually correct configuration
3. Document changes
4. Update Terraform to match
```

### Security Incident

#### If Unauthorised Changes Detected
1. **Immediate Response**
   - Lock down affected environment
   - Review audit logs in Jamf Pro
   - Check for other unauthorised changes
   - Notify security team

2. **Investigation**
   - Who made changes?
   - When were changes made?
   - What was changed?
   - Was data accessed?

3. **Remediation**
   - Revert unauthorised changes
   - Rotate all credentials
   - Review access controls
   - Implement additional monitoring

4. **Documentation**
   - Complete incident report
   - Update security procedures
   - Train team on prevention

## Backup and Recovery

### Regular Backups

Backups are created automatically before each deployment.

#### Manual Backup
```zsh
python scripts/deployment_manager.py backup \
  --environment [environment] \
  --jamf-url [url] \
  --client-id [id] \
  --client-secret [secret]
```

#### Verify Backup
```zsh
# List backups
ls -lh backups/[environment]/

# Review backup contents
cat backups/[environment]/backup_[timestamp].json | jq .
```

### Recovery Procedures

#### Full Environment Recovery
1. Identify last known good backup
2. Review backup contents
3. Restore using Terraform:
   ```zsh
   cd terraform
   terraform apply -var-file=environments/[env].tfvars
   ```

#### Partial Recovery
1. Extract specific resources from backup
2. Import into Terraform if needed
3. Apply targeted changes

## Maintenance Windows

### Scheduling
1. Coordinate with clients for maintenance windows
2. Update deployment_window in tfvars:
   ```hcl
   deployment_window = {
     enabled    = true
     start_hour = 22  # 10 PM
     end_hour   = 6   # 6 AM
     timezone   = "Europe/London"
   }
   ```
3. Schedule GitHub Actions workflow runs within window

### During Maintenance
1. Monitor deployment progress
2. Run smoke tests
3. Verify drift detection
4. Check for errors
5. Update tickets

### Post-Maintenance
1. Generate deployment report
2. Update client documentation
3. Close maintenance tickets
4. Schedule next maintenance window

## Monitoring and Alerting

### Key Metrics to Monitor
- Workflow success rate
- Drift detection frequency
- API response times
- Backup completion
- Ticket resolution time

### Alert Response Times
- **Critical**: 15 minutes
- **High**: 1 hour
- **Medium**: 4 hours
- **Low**: Next business day

## Credential Management

### OAuth Token Rotation (Every 90 Days)

#### For Jamf Pro
1. Generate new OAuth client in Jamf Pro
2. Test new credentials:
   ```zsh
   curl -X POST "[url]/api/oauth/token" \
     -d "client_id=[new_id]" \
     -d "client_secret=[new_secret]" \
     -d "grant_type=client_credentials"
   ```
3. Update GitHub Secrets
4. Test with drift detection
5. Deactivate old credentials
6. Document rotation in HaloPSA

#### For HaloPSA
1. Generate new OAuth client in HaloPSA
2. Update GitHub Secrets
3. Test integration:
   ```zsh
   python scripts/halopsa_integration.py create-ticket \
     --subject "Test" --description "Testing new credentials"
   ```
4. Revoke old credentials

## Regular Reviews

### Monthly
- Review and update this runbook
- Assess automation effectiveness
- Client satisfaction check
- Team retrospective

### Quarterly
- Security audit
- Credential rotation
- Client tenancy review
- Process improvement planning

## Contact Information

### Primary Support
- **Email**: bing@bing-bong.co.uk
- **Phone**: [Your Phone]
- **Slack**: @bing

### Escalation
1. Team Lead
2. Technical Director
3. External Support (Jamf, HaloPSA)

### On-Call Rotation
Maintain on-call schedule in HaloPSA
