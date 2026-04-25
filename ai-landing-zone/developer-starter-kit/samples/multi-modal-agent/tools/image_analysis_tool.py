"""
General-purpose image analysis tool using vision models
"""

import base64
import logging
from pathlib import Path
from typing import Dict, Any, List
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient

logger = logging.getLogger(__name__)


class ImageAnalysisTool:
    """
    General-purpose image analysis using vision models.
    
    Capabilities:
    - Scene understanding and description
    - Object detection and classification
    - Image quality assessment
    - Tag extraction
    """
    
    def __init__(self, config, credential: DefaultAzureCredential, ai_client: AIProjectClient):
        """Initialize the image analysis tool."""
        self.config = config
        self.credential = credential
        self.ai_client = ai_client
    
    async def execute(self, image_path: str) -> Dict[str, Any]:
        """
        Analyze an image using vision model.
        
        Args:
            image_path: Path to the image file
        
        Returns:
            Dictionary containing:
            - description: Detailed image description
            - objects: List of detected objects with confidence scores
            - tags: List of relevant tags
            - scene: Scene type (e.g., indoor, outdoor, cityscape)
            - quality: Image quality assessment
        """
        # Validate image
        self._validate_image(image_path)
        
        # Encode image to base64
        image_data = self._encode_image(image_path)
        
        # Create vision analysis prompt
        messages = [
            {
                "role": "system",
                "content": """You are an expert image analysis AI. Analyze images comprehensively and provide:
1. Detailed description of the scene and main subjects
2. List of detected objects with confidence scores
3. Relevant tags for categorization
4. Scene type (indoor/outdoor/cityscape/nature/etc.)
5. Image quality assessment (resolution, lighting, clarity)

Provide response in JSON format."""
            },
            {
                "role": "user",
                "content": [
                    {
                        "type": "text",
                        "text": "Please analyze this image comprehensively. Provide a detailed description, detected objects, tags, scene type, and quality assessment."
                    },
                    {
                        "type": "image_url",
                        "image_url": {
                            "url": f"data:image/jpeg;base64,{image_data}"
                        }
                    }
                ]
            }
        ]
        
        # Call vision model
        response = await self._call_vision_model(messages)
        
        # Parse response
        result = self._parse_response(response)
        
        logger.info(f"Image analysis complete: {len(result.get('objects', []))} objects detected")
        
        return result
    
    def _validate_image(self, image_path: str):
        """Validate image exists and has allowed format."""
        path = Path(image_path)
        
        if not path.exists():
            raise FileNotFoundError(f"Image not found: {image_path}")
        
        if not self.config.is_image_format_allowed(image_path):
            allowed = ', '.join(self.config.allowed_image_formats)
            raise ValueError(
                f"Unsupported image format. Allowed formats: {allowed}"
            )
        
        # Check file size
        size_bytes = path.stat().st_size
        if not self.config.is_image_size_valid(size_bytes):
            max_mb = self.config.max_image_size_mb
            actual_mb = size_bytes / (1024 * 1024)
            raise ValueError(
                f"Image too large ({actual_mb:.1f} MB). Maximum allowed: {max_mb} MB"
            )
    
    def _encode_image(self, image_path: str) -> str:
        """Encode image to base64 string."""
        with open(image_path, "rb") as image_file:
            return base64.b64encode(image_file.read()).decode('utf-8')
    
    async def _call_vision_model(self, messages: List[Dict[str, Any]]) -> str:
        """Call the vision model with the given messages."""
        try:
            # Call Azure AI Foundry vision model
            completion = self.ai_client.inference.get_chat_completions(
                model=self.config.ai_foundry_deployment,
                messages=messages,
                temperature=self.config.vision_model_temperature,
                max_tokens=self.config.vision_model_max_tokens
            )
            
            return completion.choices[0].message.content
        
        except Exception as e:
            logger.error(f"Vision model call failed: {e}")
            raise RuntimeError(f"Failed to analyze image: {e}")
    
    def _parse_response(self, response: str) -> Dict[str, Any]:
        """Parse vision model response into structured format."""
        import json
        
        try:
            # Try to parse as JSON
            result = json.loads(response)
        except json.JSONDecodeError:
            # Fallback: extract information from text response
            result = {
                "description": response,
                "objects": [],
                "tags": [],
                "scene": "unknown",
                "quality": "unknown"
            }
        
        # Ensure required fields exist
        result.setdefault("description", "No description available")
        result.setdefault("objects", [])
        result.setdefault("tags", [])
        result.setdefault("scene", "unknown")
        result.setdefault("quality", "unknown")
        
        return result
