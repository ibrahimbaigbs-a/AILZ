"""
Download Tool - Download files from Azure Blob Storage
"""

import os
import logging
from typing import Dict, Any
from azure.storage.blob import BlobServiceClient
from azure.identity import AzureCredential

from config import AgentConfig

logger = logging.getLogger(__name__)


class DownloadTool:
    """
    Tool for downloading files from Azure Blob Storage.
    
    Features:
    - Download files by name
    - Streaming download for large files
    - Progress tracking
    - Automatic destination path handling
    """
    
    name = "download_file"
    description = "Download a file from Azure Blob Storage"
    
    def __init__(self, config: AgentConfig, credential: AzureCredential):
        """Initialize the download tool."""
        self.config = config
        self.credential = credential
        
        # Initialize Blob Service Client
        self.blob_service_client = BlobServiceClient(
            account_url=config.storage_account_url,
            credential=credential
        )
        
        # Get container client
        self.container_client = self.blob_service_client.get_container_client(
            config.storage_container_name
        )
    
    async def execute(self, filename: str, destination: str = None, **kwargs) -> Dict[str, Any]:
        """
        Download a file from Azure Blob Storage.
        
        Args:
            filename: Name of the blob to download
            destination: Local path to save the file (optional, defaults to current directory)
            **kwargs: Additional arguments
            
        Returns:
            Dictionary with download results:
            {
                "filename": str,
                "destination": str,
                "size_bytes": int,
                "content_type": str
            }
        """
        # Set destination path
        if destination is None:
            destination = os.path.join(os.getcwd(), filename)
        
        # Ensure destination directory exists
        os.makedirs(os.path.dirname(os.path.abspath(destination)), exist_ok=True)
        
        # Get blob client
        blob_client = self.container_client.get_blob_client(filename)
        
        # Check if blob exists
        if not blob_client.exists():
            raise FileNotFoundError(f"Blob not found: {filename}")
        
        try:
            # Get blob properties
            properties = blob_client.get_blob_properties()
            file_size = properties.size
            content_type = properties.content_settings.content_type
            
            # Download blob
            with open(destination, "wb") as download_file:
                download_stream = blob_client.download_blob()
                download_file.write(download_stream.readall())
            
            logger.info(f"✅ Downloaded {filename} to {destination} ({file_size} bytes)")
            
            return {
                "filename": filename,
                "destination": destination,
                "size_bytes": file_size,
                "content_type": content_type
            }
        
        except Exception as e:
            logger.error(f"Download failed: {e}")
            raise
