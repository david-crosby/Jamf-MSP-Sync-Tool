#!/usr/bin/env python3
"""
HaloPSA Integration Script for Jamf MSP Automation

Provides integration with HaloPSA for ticket management, updates, and automation.
"""

import argparse
import json
import sys
from typing import Dict, List, Any, Optional
import requests
from datetime import datetime


class HaloPSAClient:
    """Client for interacting with HaloPSA API"""
    
    def __init__(self, url: str, client_id: str, client_secret: str, tenant: str):
        self.url = url.rstrip('/')
        self.client_id = client_id
        self.client_secret = client_secret
        self.tenant = tenant
        self.token = None
        self._authenticate()
    
    def _authenticate(self):
        """Authenticate with HaloPSA using OAuth"""
        auth_url = f"{self.url}/auth/token"
        
        response = requests.post(
            auth_url,
            data={
                'client_id': self.client_id,
                'client_secret': self.client_secret,
                'grant_type': 'client_credentials',
                'scope': 'all',
                'tenant': self.tenant
            },
            headers={'Content-Type': 'application/x-www-form-urlencoded'}
        )
        
        if response.status_code == 200:
            self.token = response.json()['access_token']
            print("✅ Successfully authenticated with HaloPSA")
        else:
            raise Exception(f"Authentication failed: {response.text}")
    
    def _get_headers(self) -> Dict[str, str]:
        """Get headers for API requests"""
        return {
            'Authorization': f'Bearer {self.token}',
            'Content-Type': 'application/json',
            'Accept': 'application/json'
        }
    
    def get_ticket(self, ticket_id: str) -> Optional[Dict]:
        """Get ticket by ID"""
        url = f"{self.url}/api/Tickets/{ticket_id}"
        
        response = requests.get(url, headers=self._get_headers())
        
        if response.status_code == 200:
            return response.json()
        elif response.status_code == 404:
            return None
        else:
            raise Exception(f"Failed to get ticket: {response.text}")
    
    def create_ticket(
        self,
        subject: str,
        description: str,
        category: str = 'Infrastructure',
        priority: str = 'Normal',
        link: Optional[str] = None
    ) -> Dict:
        """Create a new ticket"""
        url = f"{self.url}/api/Tickets"
        
        # Map priority to HaloPSA values
        priority_map = {
            'Low': 4,
            'Normal': 3,
            'High': 2,
            'Critical': 1
        }
        
        ticket_data = {
            'summary': subject,
            'details': description,
            'category_1': category,
            'priority_id': priority_map.get(priority, 3),
            'tickettype_id': 1,  # Service Request
            'team': 'IT Operations',
            'customfields': []
        }
        
        # Add link as custom field if provided
        if link:
            ticket_data['customfields'].append({
                'name': 'GitHub Link',
                'value': link
            })
        
        response = requests.post(
            url,
            json=[ticket_data],
            headers=self._get_headers()
        )
        
        if response.status_code in [200, 201]:
            created_ticket = response.json()[0]
            ticket_id = created_ticket['id']
            print(f"✅ Created ticket #{ticket_id}: {subject}")
            return created_ticket
        else:
            raise Exception(f"Failed to create ticket: {response.text}")
    
    def update_ticket(
        self,
        ticket_id: str,
        status: Optional[str] = None,
        comment: Optional[str] = None
    ) -> Dict:
        """Update an existing ticket"""
        # Get current ticket
        ticket = self.get_ticket(ticket_id)
        if not ticket:
            raise Exception(f"Ticket #{ticket_id} not found")
        
        updates = {'id': int(ticket_id)}
        
        # Update status if provided
        if status:
            status_map = {
                'New': 1,
                'In Progress': 2,
                'On Hold': 3,
                'Resolved': 9,
                'Closed': 10
            }
            updates['status_id'] = status_map.get(status, ticket.get('status_id'))
        
        # Add comment if provided
        if comment:
            url = f"{self.url}/api/Actions"
            action_data = [{
                'ticket_id': int(ticket_id),
                'note': comment,
                'note_html': f'<p>{comment}</p>',
                'outcome': 'Updated by Jamf Automation',
                'who_agentid': 1  # System user
            }]
            
            response = requests.post(
                url,
                json=action_data,
                headers=self._get_headers()
            )
            
            if response.status_code not in [200, 201]:
                print(f"⚠️  Warning: Failed to add comment: {response.text}")
        
        # Update ticket
        if len(updates) > 1:  # More than just ID
            url = f"{self.url}/api/Tickets"
            response = requests.post(
                url,
                json=[updates],
                headers=self._get_headers()
            )
            
            if response.status_code in [200, 201]:
                print(f"✅ Updated ticket #{ticket_id}")
                return response.json()[0]
            else:
                raise Exception(f"Failed to update ticket: {response.text}")
        
        return ticket
    
    def add_attachment(
        self,
        ticket_id: str,
        file_path: str,
        description: Optional[str] = None
    ):
        """Add an attachment to a ticket"""
        url = f"{self.url}/api/Attachment"
        
        with open(file_path, 'rb') as f:
            files = {'file': f}
            data = {
                'ticket_id': ticket_id,
                'description': description or 'Automated attachment'
            }
            
            # Note: Attachments require multipart/form-data
            headers = {
                'Authorization': f'Bearer {self.token}'
            }
            
            response = requests.post(
                url,
                files=files,
                data=data,
                headers=headers
            )
            
            if response.status_code in [200, 201]:
                print(f"✅ Added attachment to ticket #{ticket_id}")
            else:
                raise Exception(f"Failed to add attachment: {response.text}")
    
    def search_tickets(
        self,
        query: str,
        status: Optional[str] = None
    ) -> List[Dict]:
        """Search for tickets"""
        url = f"{self.url}/api/Tickets"
        
        params = {
            'search': query,
            'pageinate': True,
            'page_size': 50
        }
        
        if status:
            status_map = {
                'Open': 'status_id=1,2,3',
                'Closed': 'status_id=9,10'
            }
            params['filters'] = status_map.get(status, '')
        
        response = requests.get(
            url,
            params=params,
            headers=self._get_headers()
        )
        
        if response.status_code == 200:
            return response.json().get('tickets', [])
        else:
            raise Exception(f"Failed to search tickets: {response.text}")


def main():
    parser = argparse.ArgumentParser(
        description='HaloPSA Integration for Jamf Automation'
    )
    parser.add_argument(
        'action',
        choices=['create-ticket', 'update-ticket', 'get-ticket', 'search-tickets', 'add-attachment'],
        help='Action to perform'
    )
    
    # Ticket creation arguments
    parser.add_argument('--subject', help='Ticket subject')
    parser.add_argument('--description', help='Ticket description')
    parser.add_argument('--category', default='Infrastructure', help='Ticket category')
    parser.add_argument('--priority', default='Normal', choices=['Low', 'Normal', 'High', 'Critical'], help='Ticket priority')
    parser.add_argument('--link', help='Link to include in ticket')
    
    # Ticket update arguments
    parser.add_argument('--ticket', help='Ticket ID')
    parser.add_argument('--status', choices=['New', 'In Progress', 'On Hold', 'Resolved', 'Closed'], help='New status')
    parser.add_argument('--comment', help='Comment to add')
    
    # Search arguments
    parser.add_argument('--query', help='Search query')
    
    # Attachment arguments
    parser.add_argument('--file', help='File to attach')
    
    args = parser.parse_args()
    
    # Get HaloPSA credentials from environment
    import os
    halopsa_url = os.environ.get('HALOPSA_URL')
    halopsa_client_id = os.environ.get('HALOPSA_CLIENT_ID')
    halopsa_client_secret = os.environ.get('HALOPSA_CLIENT_SECRET')
    halopsa_tenant = os.environ.get('HALOPSA_TENANT', 'default')
    
    if not all([halopsa_url, halopsa_client_id, halopsa_client_secret]):
        print("❌ Error: HaloPSA credentials not found in environment", file=sys.stderr)
        print("   Please set HALOPSA_URL, HALOPSA_CLIENT_ID, and HALOPSA_CLIENT_SECRET", file=sys.stderr)
        sys.exit(1)
    
    try:
        # Create HaloPSA client
        client = HaloPSAClient(
            halopsa_url,
            halopsa_client_id,
            halopsa_client_secret,
            halopsa_tenant
        )
        
        # Perform action
        if args.action == 'create-ticket':
            if not args.subject or not args.description:
                parser.error('--subject and --description are required for create-ticket')
            
            ticket = client.create_ticket(
                args.subject,
                args.description,
                args.category,
                args.priority,
                args.link
            )
            print(json.dumps(ticket, indent=2))
        
        elif args.action == 'update-ticket':
            if not args.ticket:
                parser.error('--ticket is required for update-ticket')
            
            ticket = client.update_ticket(
                args.ticket,
                args.status,
                args.comment
            )
            print(json.dumps(ticket, indent=2))
        
        elif args.action == 'get-ticket':
            if not args.ticket:
                parser.error('--ticket is required for get-ticket')
            
            ticket = client.get_ticket(args.ticket)
            if ticket:
                print(json.dumps(ticket, indent=2))
            else:
                print(f"❌ Ticket #{args.ticket} not found", file=sys.stderr)
                sys.exit(1)
        
        elif args.action == 'search-tickets':
            if not args.query:
                parser.error('--query is required for search-tickets')
            
            tickets = client.search_tickets(args.query, args.status)
            print(json.dumps(tickets, indent=2))
        
        elif args.action == 'add-attachment':
            if not args.ticket or not args.file:
                parser.error('--ticket and --file are required for add-attachment')
            
            client.add_attachment(args.ticket, args.file)
        
    except Exception as e:
        print(f"❌ Error: {str(e)}", file=sys.stderr)
        sys.exit(1)


if __name__ == '__main__':
    main()
