"""
Upload Tool - Upload files to Azure Blob Storage
"""

import os
import asyncio
import logging
from typing import Dict, Any
from azure.storage.blob import BlobServiceClient, ContentSettings
from azure.identity import AzureCredential

from config import AgentConfig

logger = logging.getLogger(__name__)


class UploadTool:
    """
    Tool for uploading files to Azure Blob Storage.
    
    Features:
    - Upload files with managed identity authentication
    - Automatic content type detection
    - File size and type validation
    - Progress tracking
    - Retry logic for failed uploads
    """
    
    name = "upload_file"
    description = "Upload a file to Azure Blob Storage"
    
    def __init__(self, config: AgentConfig, credential: AzureCredential):
        """Initialize the upload tool."""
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
        
        # Create container if it doesn't exist
        try:
            if not self.container_client.exists():
                self.container_client.create_container()
                logger.info(f"Created container: {config.storage_container_name}")
        except Exception as e:
            logger.warning(f"Container creation check failed: {e}")
    
    async def execute(self, file_path: str, **kwargs) -> Dict[str, Any]:
        """
        Upload a file to Azure Blob Storage.
        
        Args:
            file_path: Path to the file to upload
            **kwargs: Additional arguments (blob_name, metadata, etc.)
            
        Returns:
            Dictionary with upload results:
            {
                "filename": str,
                "url": str,
                "size_bytes": int,
                "content_type": str,
                "upload_timestamp": str
            }
        """
        # Validate file exists
        if not os.path.exists(file_path):
            raise FileNotFoundError(f"File not found: {file_path}")
        
        # Get file info
        filename = kwargs.get('blob_name', os.path.basename(file_path))
        file_size = os.path.getsize(file_path)
        
        # Validate file type
        if not self.config.is_file_type_allowed(filename):
            allowed = ", ".join(self.config.allowed_file_types)
            raise ValueError(
                f"File type not allowed. Allowed types: {allowed}"
            )
        
        # Validate file size
        if not self.config.is_file_size_valid(file_size):
            raise ValueError(
                f"File size ({file_size / 1024 / 1024:.2f} MB) exceeds "
                f"maximum allowed ({self.config.max_file_size_mb} MB)"
            )
        
        # Detect content type
        content_type = self._detect_content_type(filename)
        
        # Get blob client
        blob_client = self.container_client.get_blob_client(filename)
        
        # Upload with retry logic
        retry_count = 0
        while retry_count <= self.config.max_retries:
            try:
                # Upload file
                with open(file_path, "rb") as data:
                    blob_client.upload_blob(
                        data,
                        overwrite=True,
                        content_settings=ContentSettings(content_type=content_type),
                        metadata=kwargs.get('metadata', {})
                    )
                
                logger.info(f"✅ Uploaded {filename} ({file_size} bytes)")
                
                # Get blob URL
                blob_url = blob_client.url
                
                return {
                    "filename": filename,
                    "url": blob_url,
                    "size_bytes": file_size,
                    "content_type": content_type,
                    "upload_timestamp": blob_client.get_blob_properties().last_modified.isoformat()
                }
            
            except Exception as e:
                retry_count += 1
                if retry_count > self.config.max_retries:
                    logger.error(f"Upload failed after {self.config.max_retries} retries: {e}")
                    raise
                
                logger.warning(f"Upload attempt {retry_count} failed: {e}. Retrying...")
                await asyncio.sleep(self.config.retry_delay * retry_count)  # Exponential backoff
    
    def _detect_content_type(self, filename: str) -> str:
        """Detect content type from filename extension."""
        extension = filename.rsplit('.', 1)[-1].lower() if '.' in filename else ''
        
        content_types = {
            'pdf': 'application/pdf',
            'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
            'jpg': 'image/jpeg',
            'jpeg': 'image/jpeg',
            'png': 'image/png',
            'gif': 'image/gif',
            'txt': 'text/plain',
            'md': 'text/markdown',
            'json': 'application/json',
            'xml': 'application/xml'
        }
        
        return content_types.get(extension, 'application/octet-stream')
