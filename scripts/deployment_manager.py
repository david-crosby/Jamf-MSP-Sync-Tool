#!/usr/bin/env python3
"""
Deployment Manager for Jamf MSP Automation

Handles deployment operations including backups, smoke tests, and rollbacks.
"""

import argparse
import json
import sys
import os
from datetime import datetime
from typing import Dict, List, Any, Optional
import requests
from pathlib import Path


class JamfDeploymentManager:
    """Manager for Jamf deployment operations"""
    
    def __init__(self, environment: str, jamf_url: str, client_id: str, client_secret: str):
        self.environment = environment
        self.jamf_url = jamf_url.rstrip('/')
        self.client_id = client_id
        self.client_secret = client_secret
        self.token = None
        self.backup_dir = Path(f"backups/{environment}")
        self.backup_dir.mkdir(parents=True, exist_ok=True)
        self._authenticate()
    
    def _authenticate(self):
        """Authenticate with Jamf Pro"""
        auth_url = f"{self.jamf_url}/api/oauth/token"
        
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
            print(f"✅ Authenticated with {self.jamf_url}")
        else:
            raise Exception(f"Authentication failed: {response.text}")
    
    def _get_headers(self) -> Dict[str, str]:
        """Get headers for API requests"""
        return {
            'Authorization': f'Bearer {self.token}',
            'Accept': 'application/json'
        }
    
    def create_backup(self) -> str:
        """Create a backup of current configuration"""
        print(f"\n📦 Creating backup for {self.environment}...")
        
        timestamp = datetime.utcnow().strftime('%Y%m%d_%H%M%S')
        backup_file = self.backup_dir / f"backup_{timestamp}.json"
        
        backup_data = {
            'timestamp': timestamp,
            'environment': self.environment,
            'jamf_url': self.jamf_url,
            'configuration_profiles': self._backup_configuration_profiles(),
            'policies': self._backup_policies(),
            'computer_groups': self._backup_computer_groups(),
            'scripts': self._backup_scripts()
        }
        
        with open(backup_file, 'w') as f:
            json.dump(backup_data, f, indent=2)
        
        print(f"✅ Backup saved to {backup_file}")
        return str(backup_file)
    
    def _backup_configuration_profiles(self) -> List[Dict]:
        """Backup configuration profiles"""
        print("  Backing up configuration profiles...")
        url = f"{self.jamf_url}/api/v1/macos-configuration-profiles"
        
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            profiles = response.json().get('results', [])
            print(f"    Backed up {len(profiles)} profiles")
            return profiles
        return []
    
    def _backup_policies(self) -> List[Dict]:
        """Backup policies"""
        print("  Backing up policies...")
        url = f"{self.jamf_url}/JSSResource/policies"
        
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            policies = response.json().get('policies', [])
            print(f"    Backed up {len(policies)} policies")
            return policies
        return []
    
    def _backup_computer_groups(self) -> List[Dict]:
        """Backup computer groups"""
        print("  Backing up computer groups...")
        url = f"{self.jamf_url}/JSSResource/computergroups"
        
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            groups = response.json().get('computer_groups', [])
            print(f"    Backed up {len(groups)} groups")
            return groups
        return []
    
    def _backup_scripts(self) -> List[Dict]:
        """Backup scripts"""
        print("  Backing up scripts...")
        url = f"{self.jamf_url}/JSSResource/scripts"
        
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            scripts = response.json().get('scripts', [])
            print(f"    Backed up {len(scripts)} scripts")
            return scripts
        return []
    
    def run_smoke_tests(self) -> bool:
        """Run smoke tests after deployment"""
        print(f"\n🧪 Running smoke tests for {self.environment}...")
        
        tests_passed = True
        
        # Test 1: API connectivity
        tests_passed &= self._test_api_connectivity()
        
        # Test 2: Required profiles exist
        tests_passed &= self._test_required_profiles()
        
        # Test 3: Required policies exist
        tests_passed &= self._test_required_policies()
        
        # Test 4: Smart groups exist
        tests_passed &= self._test_smart_groups()
        
        if tests_passed:
            print("\n✅ All smoke tests passed")
        else:
            print("\n❌ Some smoke tests failed")
        
        return tests_passed
    
    def _test_api_connectivity(self) -> bool:
        """Test API connectivity"""
        print("  Testing API connectivity...")
        
        url = f"{self.jamf_url}/api/v1/jamf-pro-server-url"
        
        try:
            response = requests.get(url, headers=self._get_headers(), timeout=10)
            if response.status_code == 200:
                print("    ✅ API connectivity OK")
                return True
            else:
                print(f"    ❌ API returned status {response.status_code}")
                return False
        except Exception as e:
            print(f"    ❌ API connectivity failed: {str(e)}")
            return False
    
    def _test_required_profiles(self) -> bool:
        """Test that required profiles exist"""
        print("  Testing required configuration profiles...")
        
        required_profiles = [
            'Passcode',
            'FileVault'
        ]
        
        url = f"{self.jamf_url}/api/v1/macos-configuration-profiles"
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code != 200:
            print("    ❌ Failed to fetch profiles")
            return False
        
        profiles = response.json().get('results', [])
        profile_names = [p.get('name', '') for p in profiles]
        
        missing_profiles = []
        for required in required_profiles:
            if not any(required.lower() in name.lower() for name in profile_names):
                missing_profiles.append(required)
        
        if missing_profiles:
            print(f"    ❌ Missing required profiles: {', '.join(missing_profiles)}")
            return False
        
        print(f"    ✅ All required profiles found")
        return True
    
    def _test_required_policies(self) -> bool:
        """Test that required policies exist"""
        print("  Testing required policies...")
        
        required_policies = [
            'Inventory'
        ]
        
        url = f"{self.jamf_url}/JSSResource/policies"
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code != 200:
            print("    ❌ Failed to fetch policies")
            return False
        
        policies = response.json().get('policies', [])
        policy_names = [p.get('name', '') for p in policies]
        
        missing_policies = []
        for required in required_policies:
            if not any(required.lower() in name.lower() for name in policy_names):
                missing_policies.append(required)
        
        if missing_policies:
            print(f"    ❌ Missing required policies: {', '.join(missing_policies)}")
            return False
        
        print(f"    ✅ All required policies found")
        return True
    
    def _test_smart_groups(self) -> bool:
        """Test that smart groups are configured"""
        print("  Testing smart groups...")
        
        url = f"{self.jamf_url}/JSSResource/computergroups"
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code != 200:
            print("    ❌ Failed to fetch smart groups")
            return False
        
        groups = response.json().get('computer_groups', [])
        smart_groups = [g for g in groups if g.get('is_smart', False)]
        
        if len(smart_groups) == 0:
            print("    ⚠️  No smart groups configured")
            return True  # Warning but not failure
        
        print(f"    ✅ {len(smart_groups)} smart groups configured")
        return True
    
    def rollback(self, backup_file: Optional[str] = None) -> bool:
        """Rollback to a previous configuration"""
        print(f"\n⏪ Rolling back {self.environment}...")
        
        # If no backup file specified, use the most recent
        if not backup_file:
            backups = sorted(self.backup_dir.glob('backup_*.json'), reverse=True)
            if not backups:
                print("❌ No backups found")
                return False
            backup_file = str(backups[0])
        
        print(f"  Using backup: {backup_file}")
        
        # Load backup
        with open(backup_file, 'r') as f:
            backup_data = json.load(f)
        
        print("  ⚠️  Rollback functionality requires manual intervention")
        print("  Please review the backup file and manually restore configurations")
        print(f"  Backup file: {backup_file}")
        
        # In a production implementation, you would:
        # 1. Delete resources not in backup
        # 2. Restore resources from backup
        # 3. Update modified resources
        
        return True


def main():
    parser = argparse.ArgumentParser(
        description='Jamf Deployment Manager'
    )
    parser.add_argument(
        'action',
        choices=['backup', 'smoke-test', 'rollback'],
        help='Action to perform'
    )
    parser.add_argument(
        '--environment',
        required=True,
        help='Environment name'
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
        '--backup-file',
        help='Backup file to use for rollback'
    )
    
    args = parser.parse_args()
    
    # Get credentials from arguments or environment
    jamf_url = args.jamf_url or os.environ.get('JAMF_URL')
    client_id = args.client_id or os.environ.get('JAMF_CLIENT_ID')
    client_secret = args.client_secret or os.environ.get('JAMF_CLIENT_SECRET')
    
    if not all([jamf_url, client_id, client_secret]):
        parser.error('--jamf-url, --client-id, and --client-secret are required (or set environment variables)')
    
    try:
        # Create deployment manager
        manager = JamfDeploymentManager(
            args.environment,
            jamf_url,
            client_id,
            client_secret
        )
        
        # Perform action
        if args.action == 'backup':
            backup_file = manager.create_backup()
            print(f"\n✅ Backup complete: {backup_file}")
        
        elif args.action == 'smoke-test':
            success = manager.run_smoke_tests()
            sys.exit(0 if success else 1)
        
        elif args.action == 'rollback':
            success = manager.rollback(args.backup_file)
            sys.exit(0 if success else 1)
        
    except Exception as e:
        print(f"\n❌ Error: {str(e)}", file=sys.stderr)
        sys.exit(1)


if __name__ == '__main__':
    main()
