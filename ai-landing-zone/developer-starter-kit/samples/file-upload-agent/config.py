"""
Configuration management for File Upload Agent
"""

import os
from dataclasses import dataclass
from typing import Optional


@dataclass
class AgentConfig:
    """Configuration for File Upload Agent."""
    
    # Azure Storage Configuration
    storage_account_url: str
    storage_container_name: str = "documents"
    
    # Azure AI Foundry Configuration
    ai_foundry_endpoint: str = ""
    ai_foundry_deployment: str = "gpt-5.1"
    
    # Azure AI Search Configuration (optional)
    search_endpoint: Optional[str] = None
    search_index_name: str = "documents-index"
    
    # Application Insights (optional)
    app_insights_connection_string: Optional[str] = None
    
    # File Upload Limits
    max_file_size_mb: int = 100
    allowed_file_types: list = None
    
    # Retry Configuration
    max_retries: int = 3
    retry_delay: int = 2  # seconds
    
    def __post_init__(self):
        """Validate configuration after initialization."""
        if not self.storage_account_url:
            raise ValueError("AZURE_STORAGE_ACCOUNT_URL is required")
        
        if not self.ai_foundry_endpoint:
            raise ValueError("AZURE_AI_FOUNDRY_ENDPOINT is required")
        
        if self.allowed_file_types is None:
            self.allowed_file_types = [
                "pdf", "docx", "xlsx", "pptx",
                "jpg", "jpeg", "png", "gif",
                "txt", "md", "json", "xml"
            ]
    
    @classmethod
    def from_env(cls) -> 'AgentConfig':
        """Create configuration from environment variables."""
        allowed_types = os.getenv("ALLOWED_FILE_TYPES", "").split(",")
        allowed_types = [t.strip() for t in allowed_types if t.strip()]
        
        return cls(
            storage_account_url=os.getenv("AZURE_STORAGE_ACCOUNT_URL", ""),
            storage_container_name=os.getenv("AZURE_STORAGE_CONTAINER_NAME", "documents"),
            ai_foundry_endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT", ""),
            ai_foundry_deployment=os.getenv("AZURE_AI_FOUNDRY_DEPLOYMENT", "gpt-5.1"),
            search_endpoint=os.getenv("AZURE_SEARCH_ENDPOINT"),
            search_index_name=os.getenv("AZURE_SEARCH_INDEX_NAME", "documents-index"),
            app_insights_connection_string=os.getenv("APPLICATIONINSIGHTS_CONNECTION_STRING"),
            max_file_size_mb=int(os.getenv("MAX_FILE_SIZE_MB", "100")),
            allowed_file_types=allowed_types if allowed_types else None,
            max_retries=int(os.getenv("MAX_RETRIES", "3")),
            retry_delay=int(os.getenv("RETRY_DELAY", "2"))
        )
    
    def is_file_type_allowed(self, filename: str) -> bool:
        """Check if file type is allowed."""
        extension = filename.rsplit('.', 1)[-1].lower() if '.' in filename else ''
        return extension in self.allowed_file_types
    
    def is_file_size_valid(self, size_bytes: int) -> bool:
        """Check if file size is within limits."""
        max_bytes = self.max_file_size_mb * 1024 * 1024
        return size_bytes <= max_bytes
