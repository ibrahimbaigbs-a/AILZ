"""
MCP Integration Helper for Python Agents

This module provides utilities for integrating MCP (Model Context Protocol) servers
into Python-based AI agents using Microsoft Agent Framework.

Usage:
    from mcp_helper import MCPIntegration
    
    # Initialize MCP integration
    mcp = MCPIntegration()
    
    # Get available MCP servers
    servers = mcp.get_available_servers()
    
    # Call MCP tool
    result = mcp.call_tool('azure-pricing', 'get_monthly_cost', {
        'product_name': 'Virtual Machines Dv5 Series',
        'region': 'westeurope'
    })
"""

import os
import json
import logging
from typing import Dict, List, Optional, Any
from dataclasses import dataclass
from pathlib import Path
import requests
from dotenv import load_dotenv

# Load MCP configuration from .env.mcp
load_dotenv('.env.mcp')

logger = logging.getLogger(__name__)


@dataclass
class MCPServerConfig:
    """Configuration for an MCP server."""
    name: str
    description: str
    url: str
    health_endpoint: str
    tools_endpoint: str
    transport: str
    enabled: bool
    timeout_seconds: int = 30
    retry_attempts: int = 3
    capabilities: List[str] = None
    authentication: Dict[str, str] = None


class MCPIntegration:
    """
    MCP Integration helper for Python agents.
    
    Provides simplified interface for calling MCP server tools from agents.
    """
    
    def __init__(self, config_path: str = None):
        """
        Initialize MCP integration.
        
        Args:
            config_path: Path to mcp_config.json (defaults to ./mcp_config.json)
        """
        self.config_path = config_path or Path(__file__).parent / 'mcp_config.json'
        self.servers: Dict[str, MCPServerConfig] = {}
        self.session = requests.Session()
        self._load_config()
    
    def _load_config(self):
        """Load MCP server configuration from JSON file."""
        try:
            if not Path(self.config_path).exists():
                logger.warning(f"MCP config not found: {self.config_path}")
                logger.info("Run deployment workflow to generate mcp_config.json")
                return
            
            with open(self.config_path, 'r') as f:
                config = json.load(f)
            
            mcp_servers = config.get('mcp_servers', {})
            for server_name, server_config in mcp_servers.items():
                self.servers[server_name] = MCPServerConfig(
                    name=server_config.get('name', server_name),
                    description=server_config.get('description', ''),
                    url=server_config.get('url', ''),
                    health_endpoint=server_config.get('health_endpoint', ''),
                    tools_endpoint=server_config.get('tools_endpoint', ''),
                    transport=server_config.get('transport', 'http'),
                    enabled=server_config.get('enabled', True),
                    timeout_seconds=server_config.get('timeout_seconds', 30),
                    retry_attempts=server_config.get('retry_attempts', 3),
                    capabilities=server_config.get('capabilities', []),
                    authentication=server_config.get('authentication')
                )
            
            logger.info(f"Loaded {len(self.servers)} MCP servers from config")
        except Exception as e:
            logger.error(f"Failed to load MCP config: {e}")
    
    def get_available_servers(self) -> List[str]:
        """
        Get list of available MCP server names.
        
        Returns:
            List of server names that are enabled and configured
        """
        return [name for name, config in self.servers.items() if config.enabled]
    
    def get_server_config(self, server_name: str) -> Optional[MCPServerConfig]:
        """
        Get configuration for a specific MCP server.
        
        Args:
            server_name: Name of the MCP server (e.g., 'azure-pricing')
        
        Returns:
            MCPServerConfig if found, None otherwise
        """
        return self.servers.get(server_name)
    
    def check_server_health(self, server_name: str) -> bool:
        """
        Check if an MCP server is healthy.
        
        Args:
            server_name: Name of the MCP server
        
        Returns:
            True if server is healthy, False otherwise
        """
        server = self.servers.get(server_name)
        if not server or not server.enabled:
            return False
        
        try:
            response = self.session.get(
                server.health_endpoint,
                timeout=server.timeout_seconds
            )
            return response.status_code == 200
        except Exception as e:
            logger.warning(f"Health check failed for {server_name}: {e}")
            return False
    
    def get_server_tools(self, server_name: str) -> List[Dict[str, Any]]:
        """
        Get available tools from an MCP server.
        
        Args:
            server_name: Name of the MCP server
        
        Returns:
            List of tool definitions
        """
        server = self.servers.get(server_name)
        if not server or not server.enabled:
            logger.error(f"MCP server not found or disabled: {server_name}")
            return []
        
        try:
            response = self.session.get(
                server.tools_endpoint,
                timeout=server.timeout_seconds
            )
            response.raise_for_status()
            return response.json().get('tools', [])
        except Exception as e:
            logger.error(f"Failed to get tools from {server_name}: {e}")
            return []
    
    def call_tool(
        self,
        server_name: str,
        tool_name: str,
        parameters: Dict[str, Any] = None
    ) -> Dict[str, Any]:
        """
        Call an MCP server tool.
        
        Args:
            server_name: Name of the MCP server (e.g., 'azure-pricing')
            tool_name: Name of the tool to call (e.g., 'get_monthly_cost')
            parameters: Tool parameters
        
        Returns:
            Tool execution result
        
        Example:
            result = mcp.call_tool('azure-pricing', 'get_monthly_cost', {
                'product_name': 'Virtual Machines Dv5 Series',
                'region': 'westeurope',
                'monthly_hours': 730
            })
        """
        server = self.servers.get(server_name)
        if not server or not server.enabled:
            return {
                'success': False,
                'error': f"MCP server not found or disabled: {server_name}"
            }
        
        # Build request payload
        payload = {
            'tool': tool_name,
            'parameters': parameters or {}
        }
        
        # Add authentication if required
        headers = {}
        if server.authentication:
            auth_type = server.authentication.get('type')
            env_var = server.authentication.get('env_var')
            
            if auth_type == 'personal_access_token' and env_var:
                token = os.getenv(env_var)
                if token:
                    headers['Authorization'] = f'Bearer {token}'
                else:
                    logger.warning(f"Authentication token not found: {env_var}")
        
        # Execute with retry logic
        last_error = None
        for attempt in range(server.retry_attempts):
            try:
                response = self.session.post(
                    f"{server.url}/execute",
                    json=payload,
                    headers=headers,
                    timeout=server.timeout_seconds
                )
                response.raise_for_status()
                return {
                    'success': True,
                    'data': response.json(),
                    'server': server_name,
                    'tool': tool_name
                }
            except Exception as e:
                last_error = e
                if attempt < server.retry_attempts - 1:
                    logger.warning(
                        f"MCP call failed (attempt {attempt + 1}/{server.retry_attempts}): {e}"
                    )
                    continue
        
        return {
            'success': False,
            'error': str(last_error),
            'server': server_name,
            'tool': tool_name
        }
    
    def get_server_descriptions(self) -> Dict[str, str]:
        """
        Get descriptions of all available MCP servers.
        
        Returns:
            Dictionary mapping server names to descriptions
        """
        return {
            name: config.description
            for name, config in self.servers.items()
            if config.enabled
        }
    
    def register_with_agent(self, agent):
        """
        Register MCP tools with a Microsoft Agent Framework agent.
        
        Args:
            agent: Agent instance from Microsoft Agent Framework
        
        Example:
            from microsoft.agents.ai.azure_ai import AzureAIAgent
            
            agent = AzureAIAgent(name="MyAgent")
            mcp.register_with_agent(agent)
        """
        for server_name in self.get_available_servers():
            tools = self.get_server_tools(server_name)
            
            for tool in tools:
                tool_name = tool.get('name')
                
                # Create wrapper function for agent
                def mcp_tool_wrapper(**kwargs):
                    return self.call_tool(server_name, tool_name, kwargs)
                
                # Register with agent
                agent.register_tool(
                    name=f"{server_name}_{tool_name}",
                    description=tool.get('description', ''),
                    function=mcp_tool_wrapper
                )
                
                logger.info(f"Registered MCP tool: {server_name}_{tool_name}")


# Convenience functions for common use cases

def get_azure_pricing(
    product_name: str,
    region: str = 'westeurope',
    monthly_hours: int = 730
) -> Dict[str, Any]:
    """
    Get monthly cost for an Azure product.
    
    Args:
        product_name: Azure product name (e.g., 'Virtual Machines Dv5 Series')
        region: Azure region (default: westeurope)
        monthly_hours: Hours per month (default: 730)
    
    Returns:
        Cost calculation result
    """
    mcp = MCPIntegration()
    return mcp.call_tool('azure-pricing', 'get_monthly_cost', {
        'product_name': product_name,
        'region': region,
        'monthly_hours': monthly_hours
    })


def search_microsoft_docs(query: str, language: str = None) -> Dict[str, Any]:
    """
    Search Microsoft Learn documentation.
    
    Args:
        query: Search query
        language: Programming language filter (optional)
    
    Returns:
        Search results
    """
    mcp = MCPIntegration()
    params = {'query': query}
    if language:
        params['language'] = language
    
    return mcp.call_tool('microsoft-learn-docs', 'search_docs', params)


def create_github_pr(
    repo: str,
    title: str,
    head: str,
    base: str = 'main',
    body: str = ''
) -> Dict[str, Any]:
    """
    Create a GitHub pull request.
    
    Args:
        repo: Repository (owner/repo)
        title: PR title
        head: Head branch
        base: Base branch (default: main)
        body: PR description
    
    Returns:
        PR creation result
    """
    mcp = MCPIntegration()
    return mcp.call_tool('github', 'create_pull_request', {
        'repo': repo,
        'title': title,
        'head': head,
        'base': base,
        'body': body
    })


# Example usage
if __name__ == '__main__':
    logging.basicConfig(level=logging.INFO)
    
    # Initialize MCP integration
    mcp = MCPIntegration()
    
    # List available servers
    print("Available MCP servers:")
    for server in mcp.get_available_servers():
        config = mcp.get_server_config(server)
        print(f"  - {server}: {config.description}")
    
    # Check server health
    print("\nServer health status:")
    for server in mcp.get_available_servers():
        healthy = mcp.check_server_health(server)
        status = "✅ Healthy" if healthy else "❌ Unhealthy"
        print(f"  - {server}: {status}")
    
    # Example: Get Azure pricing
    print("\nExample: Azure Pricing Query")
    result = get_azure_pricing(
        product_name='Virtual Machines Dv5 Series',
        region='westeurope'
    )
    if result['success']:
        print(f"  Monthly cost: ${result['data'].get('total_monthly_cost', 0):.2f}")
    else:
        print(f"  Error: {result.get('error')}")
