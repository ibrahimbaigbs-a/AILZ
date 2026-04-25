"""
Configuration management for Multi-Modal Agent
"""

import os
from dataclasses import dataclass, field
from typing import List, Optional


@dataclass
class AgentConfig:
    """Configuration for Multi-Modal Agent."""
    
    # Azure AI Foundry Configuration
    ai_foundry_endpoint: str = ""
    ai_foundry_deployment: str = "gpt-5.1"
    
    # Azure Storage Configuration (optional)
    storage_account_url: Optional[str] = None
    storage_container_name: str = "processed-images"
    
    # Application Insights (optional)
    app_insights_connection_string: Optional[str] = None
    
    # Image Processing Configuration
    max_image_size_mb: int = 20
    allowed_image_formats: List[str] = field(default_factory=lambda: [
        'png', 'jpg', 'jpeg', 'gif', 'bmp', 'tiff', 'webp'
    ])
    
    # Vision Model Configuration
    vision_model_temperature: float = 0.3
    vision_model_max_tokens: int = 4000
    
    # Security Review Configuration
    enable_security_review: bool = True
    security_frameworks: List[str] = field(default_factory=lambda: [
        'CAF',  # Cloud Adoption Framework
        'WAF',  # Well-Architected Framework
        'CIS',  # CIS Azure Foundations Benchmark
    ])
    
    # OCR Configuration
    ocr_min_confidence: float = 0.7
    ocr_preserve_layout: bool = True
    
    # Chart Analysis Configuration
    detect_anomalies: bool = True
    anomaly_threshold: float = 2.0  # Standard deviations
    
    def __post_init__(self):
        """Validate configuration after initialization."""
        if not self.ai_foundry_endpoint:
            raise ValueError(
                "AZURE_AI_FOUNDRY_ENDPOINT is required. "
                "Get it from Azure AI Foundry portal: Settings → Deployments"
            )
        
        # Set default allowed formats if None
        if self.allowed_image_formats is None:
            self.allowed_image_formats = ['png', 'jpg', 'jpeg', 'gif', 'bmp', 'tiff', 'webp']
        
        # Validate temperature range
        if not 0.0 <= self.vision_model_temperature <= 1.0:
            raise ValueError("vision_model_temperature must be between 0.0 and 1.0")
        
        # Validate max tokens
        if self.vision_model_max_tokens < 100:
            raise ValueError("vision_model_max_tokens must be at least 100")
    
    @classmethod
    def from_env(cls) -> 'AgentConfig':
        """Load configuration from environment variables."""
        return cls(
            # Azure AI Foundry
            ai_foundry_endpoint=os.getenv('AZURE_AI_FOUNDRY_ENDPOINT', ''),
            ai_foundry_deployment=os.getenv('AZURE_AI_FOUNDRY_DEPLOYMENT', 'gpt-5.1'),
            
            # Azure Storage
            storage_account_url=os.getenv('AZURE_STORAGE_ACCOUNT_URL'),
            storage_container_name=os.getenv('AZURE_STORAGE_CONTAINER_NAME', 'processed-images'),
            
            # Application Insights
            app_insights_connection_string=os.getenv('AZURE_APP_INSIGHTS_CONNECTION_STRING'),
            
            # Image Processing
            max_image_size_mb=int(os.getenv('MAX_IMAGE_SIZE_MB', '20')),
            allowed_image_formats=os.getenv('ALLOWED_IMAGE_FORMATS', 'png,jpg,jpeg,gif,bmp,tiff,webp').split(','),
            
            # Vision Model
            vision_model_temperature=float(os.getenv('VISION_MODEL_TEMPERATURE', '0.3')),
            vision_model_max_tokens=int(os.getenv('VISION_MODEL_MAX_TOKENS', '4000')),
            
            # Security Review
            enable_security_review=os.getenv('ENABLE_SECURITY_REVIEW', 'true').lower() == 'true',
            security_frameworks=os.getenv('SECURITY_FRAMEWORKS', 'CAF,WAF,CIS').split(','),
            
            # OCR
            ocr_min_confidence=float(os.getenv('OCR_MIN_CONFIDENCE', '0.7')),
            ocr_preserve_layout=os.getenv('OCR_PRESERVE_LAYOUT', 'true').lower() == 'true',
            
            # Chart Analysis
            detect_anomalies=os.getenv('DETECT_ANOMALIES', 'true').lower() == 'true',
            anomaly_threshold=float(os.getenv('ANOMALY_THRESHOLD', '2.0')),
        )
    
    def is_image_format_allowed(self, filename: str) -> bool:
        """Check if image format is allowed."""
        extension = filename.rsplit('.', 1)[-1].lower() if '.' in filename else ''
        return extension in self.allowed_image_formats
    
    def is_image_size_valid(self, size_bytes: int) -> bool:
        """Check if image size is within allowed limit."""
        max_bytes = self.max_image_size_mb * 1024 * 1024
        return size_bytes <= max_bytes
