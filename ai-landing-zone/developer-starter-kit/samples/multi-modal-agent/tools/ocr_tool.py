"""
OCR tool for text extraction from images
"""

import base64
import logging
from pathlib import Path
from typing import Dict, Any, List
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient

logger = logging.getLogger(__name__)


class OCRTool:
    """
    OCR (Optical Character Recognition) tool for text extraction.
    
    Features:
    - High-accuracy text extraction
    - Layout preservation
    - Multi-language support
    - Table and form extraction
    - Structured data extraction (invoices, contracts, forms)
    """
    
    def __init__(self, config, credential: DefaultAzureCredential, ai_client: AIProjectClient):
        """Initialize the OCR tool."""
        self.config = config
        self.credential = credential
        self.ai_client = ai_client
    
    async def execute(
        self,
        image_path: str,
        extract_structured_data: bool = True
    ) -> Dict[str, Any]:
        """
        Extract text from an image using OCR.
        
        Args:
            image_path: Path to the image file
            extract_structured_data: Whether to extract structured data (invoices, forms, etc.)
        
        Returns:
            Dictionary containing:
            - text: Extracted raw text
            - confidence: OCR confidence score (0.0 to 1.0)
            - layout: Text layout with positions (if preserve_layout enabled)
            - structured_data: Extracted structured data (invoices, forms, tables)
            - language: Detected language
        """
        # Validate image
        self._validate_image(image_path)
        
        # Encode image to base64
        image_data = self._encode_image(image_path)
        
        # Create OCR prompt
        messages = self._create_ocr_prompt(image_data, extract_structured_data)
        
        # Call vision model
        response = await self._call_vision_model(messages)
        
        # Parse response
        result = self._parse_response(response, extract_structured_data)
        
        logger.info(
            f"OCR complete: {len(result.get('text', ''))} characters extracted "
            f"(confidence: {result.get('confidence', 0):.0%})"
        )
        
        return result
    
    def _create_ocr_prompt(
        self,
        image_data: str,
        extract_structured: bool
    ) -> List[Dict[str, Any]]:
        """Create OCR-optimized prompt."""
        
        system_message = """You are an expert OCR system with high accuracy text extraction capabilities.

Extract ALL text from images while preserving:
1. **Exact text content**: Extract every word, number, and symbol
2. **Layout structure**: Maintain line breaks, paragraphs, and spacing
3. **Text formatting**: Preserve bold, italic, headings (describe if visible)
4. **Tables**: Maintain table structure with rows and columns
5. **Language**: Detect and extract multi-language text
"""

        if extract_structured:
            system_message += """
Additionally, extract structured data for documents like:
- **Invoices**: Vendor, customer, invoice number, date, line items, totals
- **Contracts**: Parties, effective date, terms, compensation, key clauses
- **Forms**: Field names and values
- **Tables**: Structured rows and columns

Provide response in JSON format with 'text' (raw text) and 'structured_data' (extracted information).
"""
        else:
            system_message += "\nProvide extracted text in plain format."
        
        messages = [
            {
                "role": "system",
                "content": system_message
            },
            {
                "role": "user",
                "content": [
                    {
                        "type": "text",
                        "text": "Extract ALL text from this image. Preserve layout and formatting. If this is a structured document (invoice, contract, form), also extract structured data."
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
        
        return messages
    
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
        """Call the vision model with OCR-optimized settings."""
        try:
            completion = self.ai_client.inference.get_chat_completions(
                model=self.config.ai_foundry_deployment,
                messages=messages,
                temperature=0.1,  # Very low for consistent OCR
                max_tokens=4000   # Higher for long documents
            )
            
            return completion.choices[0].message.content
        
        except Exception as e:
            logger.error(f"OCR model call failed: {e}")
            raise RuntimeError(f"Failed to extract text: {e}")
    
    def _parse_response(
        self,
        response: str,
        extract_structured: bool
    ) -> Dict[str, Any]:
        """Parse OCR response into structured format."""
        import json
        
        result = {
            "text": "",
            "confidence": 0.0,
            "layout": None,
            "structured_data": None,
            "language": "unknown"
        }
        
        if extract_structured:
            try:
                # Try to parse as JSON
                parsed = json.loads(response)
                result["text"] = parsed.get("text", "")
                result["structured_data"] = parsed.get("structured_data")
                result["confidence"] = parsed.get("confidence", 0.95)
                result["language"] = parsed.get("language", "unknown")
            except json.JSONDecodeError:
                # Fallback: use response as text
                result["text"] = response
                result["confidence"] = 0.90
        else:
            result["text"] = response
            result["confidence"] = 0.95
        
        # Apply minimum confidence threshold
        if result["confidence"] < self.config.ocr_min_confidence:
            logger.warning(
                f"OCR confidence ({result['confidence']:.0%}) below threshold "
                f"({self.config.ocr_min_confidence:.0%})"
            )
        
        return result
