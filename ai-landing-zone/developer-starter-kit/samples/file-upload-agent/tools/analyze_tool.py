"""
Analyze Tool - AI-powered document analysis using multi-modal capabilities
"""

import base64
import logging
from typing import Dict, Any, List
from azure.ai.projects import AIProjectClient
from azure.identity import AzureCredential

from config import AgentConfig

logger = logging.getLogger(__name__)


class AnalyzeTool:
    """
    Tool for AI-powered document and image analysis.
    
    Features:
    - Multi-modal analysis (text + vision)
    - Document classification
    - Key information extraction
    - OCR for scanned documents
    - Image understanding
    """
    
    name = "analyze_document"
    description = "Analyze a document or image using AI (supports text and vision)"
    
    def __init__(self, config: AgentConfig, credential: AzureCredential):
        """Initialize the analyze tool."""
        self.config = config
        self.credential = credential
        
        # Initialize AI Project Client
        self.ai_client = AIProjectClient(
            endpoint=config.ai_foundry_endpoint,
            credential=credential
        )
    
    async def execute(self, file_path: str, analysis_type: str = "general", **kwargs) -> Dict[str, Any]:
        """
        Analyze a document or image using AI.
        
        Args:
            file_path: Path to the file to analyze
            analysis_type: Type of analysis - "general", "invoice", "contract", "diagram", "ocr"
            **kwargs: Additional arguments (custom_prompt, extract_fields, etc.)
            
        Returns:
            Dictionary with analysis results:
            {
                "document_type": str,
                "summary": str,
                "key_entities": List[str],
                "extracted_data": Dict[str, Any],
                "confidence": float
            }
        """
        # Determine if file is an image
        is_image = self._is_image_file(file_path)
        
        # Build analysis prompt based on type
        prompt = self._build_analysis_prompt(analysis_type, kwargs.get('custom_prompt'))
        
        # Prepare content for AI model
        if is_image:
            # Encode image to base64 for vision model
            with open(file_path, "rb") as image_file:
                image_data = base64.b64encode(image_file.read()).decode('utf-8')
            
            # Use vision-enabled model
            messages = [
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": prompt},
                        {
                            "type": "image_url",
                            "image_url": {"url": f"data:image/jpeg;base64,{image_data}"}
                        }
                    ]
                }
            ]
        else:
            # Text-based document
            with open(file_path, "r", encoding='utf-8', errors='ignore') as doc_file:
                document_text = doc_file.read()
            
            messages = [
                {
                    "role": "user",
                    "content": f"{prompt}\n\nDocument content:\n{document_text}"
                }
            ]
        
        try:
            # Call AI model
            response = self.ai_client.inference.chat.completions.create(
                model=self.config.ai_foundry_deployment,
                messages=messages,
                temperature=0.3,  # Low temperature for consistent analysis
                max_tokens=2000
            )
            
            # Extract response
            analysis_result = response.choices[0].message.content
            
            # Parse structured results (simplified - production would use function calling)
            parsed_results = self._parse_analysis_results(analysis_result, analysis_type)
            
            logger.info(f"✅ Analyzed {file_path} (type: {analysis_type})")
            
            return parsed_results
        
        except Exception as e:
            logger.error(f"Analysis failed: {e}")
            raise
    
    def _is_image_file(self, file_path: str) -> bool:
        """Check if file is an image based on extension."""
        image_extensions = {'.jpg', '.jpeg', '.png', '.gif', '.bmp', '.tiff'}
        extension = file_path.lower().rsplit('.', 1)[-1] if '.' in file_path else ''
        return f'.{extension}' in image_extensions
    
    def _build_analysis_prompt(self, analysis_type: str, custom_prompt: str = None) -> str:
        """Build analysis prompt based on analysis type."""
        if custom_prompt:
            return custom_prompt
        
        prompts = {
            "general": """Analyze this document and provide:
                1. Document type/category
                2. Brief summary (2-3 sentences)
                3. Key entities mentioned (people, organizations, dates, amounts)
                4. Main topics/themes""",
            
            "invoice": """Analyze this invoice and extract:
                1. Vendor/supplier name
                2. Invoice number and date
                3. Total amount and currency
                4. Line items (description, quantity, price)
                5. Payment terms and due date""",
            
            "contract": """Analyze this contract and extract:
                1. Contract type and parties involved
                2. Effective date and term/duration
                3. Key obligations and deliverables
                4. Payment terms and amounts
                5. Termination clauses""",
            
            "diagram": """Analyze this architecture diagram and describe:
                1. Type of diagram (network, system, flowchart, etc.)
                2. Main components and their relationships
                3. Data/control flow paths
                4. Technologies or services identified
                5. Potential security or design considerations""",
            
            "ocr": """Extract all visible text from this document/image.
                Preserve formatting and structure as much as possible.
                Indicate any areas that are unclear or illegible."""
        }
        
        return prompts.get(analysis_type, prompts["general"])
    
    def _parse_analysis_results(self, raw_result: str, analysis_type: str) -> Dict[str, Any]:
        """Parse AI response into structured format."""
        # Simplified parsing - production would use JSON mode or function calling
        return {
            "document_type": analysis_type,
            "summary": raw_result[:200] + "..." if len(raw_result) > 200 else raw_result,
            "full_analysis": raw_result,
            "key_entities": [],  # Would extract from response in production
            "extracted_data": {},  # Would parse structured data in production
            "confidence": 0.85  # Would calculate from model scores in production
        }
