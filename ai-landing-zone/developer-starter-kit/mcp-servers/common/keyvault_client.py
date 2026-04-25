"""
Azure Key Vault Client for MCP Servers
Securely retrieves secrets using managed identity authentication.
"""

from azure.identity import ManagedIdentityCredential, DefaultAzureCredential
from azure.keyvault.secrets import SecretClient
from azure.core.exceptions import AzureError
import os
import logging
from typing import Optional
from functools import lru_cache

logger = logging.getLogger(__name__)


class KeyVaultClient:
    """Client for retrieving secrets from Azure Key Vault using managed identity"""
    
    def __init__(self, vault_name: Optional[str] = None):
        """
        Initialize Key Vault client with managed identity.
        
        Args:
            vault_name: Name of the Key Vault (defaults to KEY_VAULT_NAME env var)
        """
        self.vault_name = vault_name or os.getenv('KEY_VAULT_NAME')
        
        if not self.vault_name:
            raise ValueError("KEY_VAULT_NAME environment variable is required")
        
        self.vault_url = f"https://{self.vault_name}.vault.azure.net"
        
        # Use ManagedIdentityCredential in Azure, fallback to DefaultAzureCredential for local dev
        try:
            self.credential = ManagedIdentityCredential()
            logger.info("Using ManagedIdentityCredential for Key Vault access")
        except Exception as e:
            logger.warning(f"ManagedIdentityCredential failed: {e}. Falling back to DefaultAzureCredential")
            self.credential = DefaultAzureCredential()
        
        self.client = SecretClient(vault_url=self.vault_url, credential=self.credential)
        logger.info(f"Initialized Key Vault client for: {self.vault_url}")
    
    @lru_cache(maxsize=128)
    def get_secret(self, secret_name: str) -> str:
        """
        Retrieve secret from Key Vault with caching.
        
        Args:
            secret_name: Name of the secret in Key Vault
        
        Returns:
            Secret value as string
        
        Raises:
            AzureError: If secret retrieval fails
        """
        try:
            logger.info(f"Retrieving secret: {secret_name}")
            secret = self.client.get_secret(secret_name)
            
            # Log access for audit (without exposing value)
            logger.info(
                f"Secret retrieved successfully: {secret_name}",
                extra={
                    'custom_dimensions': {
                        'secret_name': secret_name,
                        'vault_name': self.vault_name,
                        'event_type': 'secret_access',
                        'success': True
                    }
                }
            )
            
            return secret.value
        
        except AzureError as e:
            logger.error(
                f"Failed to retrieve secret: {secret_name} - {str(e)}",
                extra={
                    'custom_dimensions': {
                        'secret_name': secret_name,
                        'vault_name': self.vault_name,
                        'event_type': 'secret_access',
                        'success': False,
                        'error': str(e)
                    }
                }
            )
            raise
    
    def get_secret_safe(self, secret_name: str, default: Optional[str] = None) -> Optional[str]:
        """
        Retrieve secret with fallback to default value if retrieval fails.
        
        Args:
            secret_name: Name of the secret in Key Vault
            default: Default value to return on failure
        
        Returns:
            Secret value or default value
        """
        try:
            return self.get_secret(secret_name)
        except Exception as e:
            logger.warning(f"Secret retrieval failed, using default: {secret_name} - {str(e)}")
            return default
    
    def list_secrets(self) -> list:
        """
        List all secret names in the Key Vault (for debugging).
        
        Returns:
            List of secret names
        """
        try:
            secret_properties = self.client.list_properties_of_secrets()
            secrets = [prop.name for prop in secret_properties]
            logger.info(f"Listed {len(secrets)} secrets from Key Vault")
            return secrets
        except AzureError as e:
            logger.error(f"Failed to list secrets: {str(e)}")
            return []


# Global instance (lazy initialization)
_key_vault_client: Optional[KeyVaultClient] = None


def get_key_vault_client() -> KeyVaultClient:
    """
    Get or create singleton Key Vault client instance.
    
    Returns:
        KeyVaultClient instance
    """
    global _key_vault_client
    
    if _key_vault_client is None:
        _key_vault_client = KeyVaultClient()
    
    return _key_vault_client


def get_mcp_secret(secret_name: Optional[str] = None) -> str:
    """
    Convenience function to retrieve MCP server secret.
    Uses SECRET_NAME environment variable if secret_name not provided.
    
    Args:
        secret_name: Name of the secret (defaults to SECRET_NAME env var)
    
    Returns:
        Secret value
    
    Raises:
        ValueError: If secret_name not provided and SECRET_NAME env var not set
        AzureError: If secret retrieval fails
    """
    secret_name = secret_name or os.getenv('SECRET_NAME')
    
    if not secret_name:
        raise ValueError("secret_name parameter or SECRET_NAME environment variable is required")
    
    client = get_key_vault_client()
    return client.get_secret(secret_name)


# Example usage in MCP server
if __name__ == "__main__":
    import sys
    
    # Configure logging
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
    )
    
    try:
        # Example 1: Get GitHub PAT using environment variables
        os.environ['KEY_VAULT_NAME'] = 'kv-mcp-myproject-dev'
        os.environ['SECRET_NAME'] = 'github-pat'
        
        github_pat = get_mcp_secret()
        print(f"✅ GitHub PAT retrieved successfully (length: {len(github_pat)})")
        
        # Example 2: Get Azure DevOps PAT explicitly
        client = get_key_vault_client()
        azure_devops_pat = client.get_secret('azure-devops-pat')
        print(f"✅ Azure DevOps PAT retrieved successfully (length: {len(azure_devops_pat)})")
        
        # Example 3: List all secrets (for debugging)
        secrets = client.list_secrets()
        print(f"✅ Available secrets: {', '.join(secrets)}")
        
    except Exception as e:
        print(f"❌ Error: {str(e)}")
        sys.exit(1)
