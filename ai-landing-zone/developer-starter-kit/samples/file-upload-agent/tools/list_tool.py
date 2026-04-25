"""
List Tool - List files in Azure Blob Storage with filtering
"""

import logging
from typing import Dict, Any, List
from datetime import datetime
from azure.storage.blob import BlobServiceClient
from azure.identity import AzureCredential

from config import AgentConfig

logger = logging.getLogger(__name__)


class ListTool:
    """
    Tool for listing files in Azure Blob Storage.
    
    Features:
    - List all files in container
    - Filter by file type
    - Filter by date range
    - Filter by size
    - Sort by name, date, or size
    """
    
    name = "list_files"
    description = "List all uploaded files with optional filtering"
    
    def __init__(self, config: AgentConfig, credential: AzureCredential):
        """Initialize the list tool."""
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
    
    async def execute(
        self, 
        file_type: str = None,
        min_size_mb: float = None,
        max_size_mb: float = None,
        uploaded_after: str = None,
        uploaded_before: str = None,
        sort_by: str = "name",
        **kwargs
    ) -> Dict[str, Any]:
        """
        List files in Azure Blob Storage with optional filtering.
        
        Args:
            file_type: Filter by file extension (e.g., "pdf", "docx")
            min_size_mb: Minimum file size in MB
            max_size_mb: Maximum file size in MB
            uploaded_after: ISO format date string (e.g., "2024-01-01")
            uploaded_before: ISO format date string
            sort_by: Sort field - "name", "date", "size" (default: "name")
            **kwargs: Additional arguments
            
        Returns:
            Dictionary with file list:
            {
                "files": List[Dict],
                "total_count": int,
                "total_size_mb": float
            }
        """
        try:
            # List all blobs
            blob_list = self.container_client.list_blobs()
            
            # Collect file information
            files = []
            total_size = 0
            
            for blob in blob_list:
                # Get blob metadata
                file_info = {
                    "filename": blob.name,
                    "size_bytes": blob.size,
                    "size_mb": round(blob.size / 1024 / 1024, 2),
                    "content_type": blob.content_settings.content_type if blob.content_settings else "unknown",
                    "upload_date": blob.last_modified.isoformat() if blob.last_modified else None,
                    "url": f"{self.config.storage_account_url}/{self.config.storage_container_name}/{blob.name}"
                }
                
                # Apply filters
                if file_type and not blob.name.lower().endswith(f".{file_type.lower()}"):
                    continue
                
                if min_size_mb and file_info["size_mb"] < min_size_mb:
                    continue
                
                if max_size_mb and file_info["size_mb"] > max_size_mb:
                    continue
                
                if uploaded_after:
                    after_date = datetime.fromisoformat(uploaded_after.replace('Z', '+00:00'))
                    if blob.last_modified < after_date:
                        continue
                
                if uploaded_before:
                    before_date = datetime.fromisoformat(uploaded_before.replace('Z', '+00:00'))
                    if blob.last_modified > before_date:
                        continue
                
                files.append(file_info)
                total_size += blob.size
            
            # Sort files
            if sort_by == "date":
                files.sort(key=lambda x: x["upload_date"] or "", reverse=True)
            elif sort_by == "size":
                files.sort(key=lambda x: x["size_bytes"], reverse=True)
            else:  # name
                files.sort(key=lambda x: x["filename"])
            
            logger.info(f"✅ Listed {len(files)} files (total: {total_size / 1024 / 1024:.2f} MB)")
            
            return {
                "files": files,
                "total_count": len(files),
                "total_size_mb": round(total_size / 1024 / 1024, 2)
            }
        
        except Exception as e:
            logger.error(f"List files failed: {e}")
            raise
