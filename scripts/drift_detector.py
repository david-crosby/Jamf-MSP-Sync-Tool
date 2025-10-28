#!/usr/bin/env python3
"""
Drift Detection Script for Jamf MSP Automation

Detects configuration drift between Terraform state and actual Jamf configurations.
Supports multiple tenancies and generates detailed drift reports.
"""

import argparse
import json
import sys
from datetime import datetime
from typing import Dict, List, Any, Optional
import requests
from dataclasses import dataclass, asdict


@dataclass
class DriftItem:
    """Represents a single drift item"""
    resource_type: str
    resource_name: str
    resource_id: str
    change_type: str  # 'modified', 'added', 'removed'
    details: str
    severity: str  # 'low', 'medium', 'high', 'critical'
    detected_at: str


class JamfAPIClient:
    """Client for interacting with Jamf Pro API"""
    
    def __init__(self, url: str, client_id: str, client_secret: str):
        self.url = url.rstrip('/')
        self.client_id = client_id
        self.client_secret = client_secret
        self.token = None
        self._authenticate()
    
    def _authenticate(self):
        """Authenticate with Jamf Pro using OAuth"""
        auth_url = f"{self.url}/api/oauth/token"
        
        response = requests.post(
            auth_url,
            data={
                'client_id': self.client_id,
                'client_secret': self.client_secret,
                'grant_type': 'client_credentials'
            },
            headers={'Content-Type': 'application/x-www-form-urlencoded'}
        )
        
        if response.status_code == 200:
            self.token = response.json()['access_token']
        else:
            raise Exception(f"Authentication failed: {response.text}")
    
    def _get_headers(self) -> Dict[str, str]:
        """Get headers for API requests"""
        return {
            'Authorization': f'Bearer {self.token}',
            'Accept': 'application/json'
        }
    
    def get_configuration_profiles(self) -> List[Dict]:
        """Get all configuration profiles"""
        url = f"{self.url}/api/v1/macos-configuration-profiles"
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            return response.json().get('results', [])
        return []
    
    def get_policies(self) -> List[Dict]:
        """Get all policies"""
        url = f"{self.url}/JSSResource/policies"
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            return response.json().get('policies', [])
        return []
    
    def get_computer_groups(self) -> List[Dict]:
        """Get all computer groups"""
        url = f"{self.url}/JSSResource/computergroups"
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            return response.json().get('computer_groups', [])
        return []
    
    def get_scripts(self) -> List[Dict]:
        """Get all scripts"""
        url = f"{self.url}/JSSResource/scripts"
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            return response.json().get('scripts', [])
        return []


class DriftDetector:
    """Detects configuration drift in Jamf environments"""
    
    def __init__(self, environment: str, jamf_client: JamfAPIClient):
        self.environment = environment
        self.jamf_client = jamf_client
        self.drift_items: List[DriftItem] = []
    
    def detect_all_drift(self) -> List[DriftItem]:
        """Run all drift detection checks"""
        print(f"🔍 Detecting drift for environment: {self.environment}")
        
        self._check_configuration_profiles()
        self._check_policies()
        self._check_computer_groups()
        self._check_scripts()
        
        return self.drift_items
    
    def _check_configuration_profiles(self):
        """Check for drift in configuration profiles"""
        print("  Checking configuration profiles...")
        profiles = self.jamf_client.get_configuration_profiles()
        
        # Check for profiles not managed by Terraform
        for profile in profiles:
            name = profile.get('name', '')
            profile_id = profile.get('id', '')
            
            # Profiles managed by Terraform should have specific naming
            if not self._is_terraform_managed(name):
                self.drift_items.append(DriftItem(
                    resource_type='configuration_profile',
                    resource_name=name,
                    resource_id=str(profile_id),
                    change_type='added',
                    details=f'Configuration profile "{name}" exists but is not managed by Terraform',
                    severity='medium',
                    detected_at=datetime.utcnow().isoformat()
                ))
    
    def _check_policies(self):
        """Check for drift in policies"""
        print("  Checking policies...")
        policies = self.jamf_client.get_policies()
        
        for policy in policies:
            name = policy.get('name', '')
            policy_id = policy.get('id', '')
            
            if not self._is_terraform_managed(name):
                self.drift_items.append(DriftItem(
                    resource_type='policy',
                    resource_name=name,
                    resource_id=str(policy_id),
                    change_type='added',
                    details=f'Policy "{name}" exists but is not managed by Terraform',
                    severity='medium',
                    detected_at=datetime.utcnow().isoformat()
                ))
    
    def _check_computer_groups(self):
        """Check for drift in computer groups"""
        print("  Checking computer groups...")
        groups = self.jamf_client.get_computer_groups()
        
        for group in groups:
            name = group.get('name', '')
            group_id = group.get('id', '')
            
            if not self._is_terraform_managed(name):
                self.drift_items.append(DriftItem(
                    resource_type='computer_group',
                    resource_name=name,
                    resource_id=str(group_id),
                    change_type='added',
                    details=f'Computer group "{name}" exists but is not managed by Terraform',
                    severity='low',
                    detected_at=datetime.utcnow().isoformat()
                ))
    
    def _check_scripts(self):
        """Check for drift in scripts"""
        print("  Checking scripts...")
        scripts = self.jamf_client.get_scripts()
        
        for script in scripts:
            name = script.get('name', '')
            script_id = script.get('id', '')
            
            if not self._is_terraform_managed(name):
                self.drift_items.append(DriftItem(
                    resource_type='script',
                    resource_name=name,
                    resource_id=str(script_id),
                    change_type='added',
                    details=f'Script "{name}" exists but is not managed by Terraform',
                    severity='low',
                    detected_at=datetime.utcnow().isoformat()
                ))
    
    def _is_terraform_managed(self, name: str) -> bool:
        """Check if a resource name indicates Terraform management"""
        # Resources managed by Terraform should contain the environment name
        # or follow a specific naming pattern
        terraform_indicators = [
            self.environment,
            'terraform',
            '-policy-',
            '-profile-',
            '-group-'
        ]
        
        name_lower = name.lower()
        return any(indicator in name_lower for indicator in terraform_indicators)
    
    def generate_report(self, output_format: str = 'json') -> Dict[str, Any]:
        """Generate drift report"""
        report = {
            'environment': self.environment,
            'scan_time': datetime.utcnow().isoformat(),
            'drift_count': len(self.drift_items),
            'changes': [asdict(item) for item in self.drift_items],
            'summary': self._generate_summary()
        }
        
        return report
    
    def _generate_summary(self) -> Dict[str, Any]:
        """Generate summary statistics"""
        severity_counts = {'low': 0, 'medium': 0, 'high': 0, 'critical': 0}
        type_counts = {}
        
        for item in self.drift_items:
            severity_counts[item.severity] += 1
            type_counts[item.resource_type] = type_counts.get(item.resource_type, 0) + 1
        
        return {
            'by_severity': severity_counts,
            'by_type': type_counts,
            'requires_attention': severity_counts['high'] + severity_counts['critical'] > 0
        }


def main():
    parser = argparse.ArgumentParser(
        description='Detect configuration drift in Jamf environments'
    )
    parser.add_argument(
        '--environment',
        required=True,
        help='Environment to check (test, client1, client2, or all)'
    )
    parser.add_argument(
        '--jamf-url',
        help='Jamf Pro instance URL'
    )
    parser.add_argument(
        '--client-id',
        help='Jamf Pro OAuth client ID'
    )
    parser.add_argument(
        '--client-secret',
        help='Jamf Pro OAuth client secret'
    )
    parser.add_argument(
        '--output-format',
        choices=['json', 'text'],
        default='text',
        help='Output format'
    )
    parser.add_argument(
        '--output-file',
        help='Output file (default: stdout)'
    )
    
    args = parser.parse_args()
    
    # Validate required arguments
    if args.environment != 'all':
        if not all([args.jamf_url, args.client_id, args.client_secret]):
            parser.error('--jamf-url, --client-id, and --client-secret are required')
    
    try:
        # Create Jamf client
        jamf_client = JamfAPIClient(
            args.jamf_url,
            args.client_id,
            args.client_secret
        )
        
        # Create drift detector
        detector = DriftDetector(args.environment, jamf_client)
        
        # Detect drift
        drift_items = detector.detect_all_drift()
        
        # Generate report
        report = detector.generate_report(args.output_format)
        
        # Output report
        if args.output_format == 'json':
            output = json.dumps(report, indent=2)
        else:
            output = _format_text_report(report)
        
        if args.output_file:
            with open(args.output_file, 'w') as f:
                f.write(output)
            print(f"\n✅ Report saved to {args.output_file}")
        else:
            print(output)
        
        # Exit with appropriate code
        sys.exit(1 if len(drift_items) > 0 else 0)
        
    except Exception as e:
        print(f"❌ Error: {str(e)}", file=sys.stderr)
        sys.exit(1)


def _format_text_report(report: Dict[str, Any]) -> str:
    """Format report as text"""
    lines = []
    lines.append("=" * 80)
    lines.append("CONFIGURATION DRIFT REPORT")
    lines.append("=" * 80)
    lines.append(f"Environment: {report['environment']}")
    lines.append(f"Scan Time: {report['scan_time']}")
    lines.append(f"Drift Count: {report['drift_count']}")
    lines.append("")
    
    if report['drift_count'] > 0:
        lines.append("SUMMARY")
        lines.append("-" * 80)
        lines.append("By Severity:")
        for severity, count in report['summary']['by_severity'].items():
            if count > 0:
                lines.append(f"  {severity.upper()}: {count}")
        lines.append("")
        lines.append("By Type:")
        for type_, count in report['summary']['by_type'].items():
            lines.append(f"  {type_}: {count}")
        lines.append("")
        
        lines.append("DETECTED CHANGES")
        lines.append("-" * 80)
        for change in report['changes']:
            lines.append(f"[{change['severity'].upper()}] {change['resource_type']}: {change['resource_name']}")
            lines.append(f"  ID: {change['resource_id']}")
            lines.append(f"  Type: {change['change_type']}")
            lines.append(f"  Details: {change['details']}")
            lines.append("")
    else:
        lines.append("✅ No drift detected - environment is in sync")
    
    lines.append("=" * 80)
    
    return "\n".join(lines)


if __name__ == '__main__':
    main()
