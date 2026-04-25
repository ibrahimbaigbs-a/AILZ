"""
Image comparison tool for side-by-side analysis
"""

import base64
import logging
from pathlib import Path
from typing import Dict, Any, List
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient

logger = logging.getLogger(__name__)


class CompareImagesTool:
    """
    Image comparison tool for side-by-side analysis.
    
    Features:
    - Side-by-side image comparison
    - Difference detection and highlighting
    - Change categorization (additions, removals, modifications)
    - Impact analysis (cost, security, performance)
    - Before/after scenario analysis
    """
    
    def __init__(self, config, credential: DefaultAzureCredential, ai_client: AIProjectClient):
        """Initialize the image comparison tool."""
        self.config = config
        self.credential = credential
        self.ai_client = ai_client
    
    async def execute(
        self,
        image1_path: str,
        image2_path: str,
        analysis_type: str = "infrastructure_changes"
    ) -> Dict[str, Any]:
        """
        Compare two images side-by-side.
        
        Args:
            image1_path: Path to the first image (before/baseline)
            image2_path: Path to the second image (after/comparison)
            analysis_type: Type of comparison:
                - "infrastructure_changes": Azure architecture changes
                - "general": General visual differences
                - "ui_changes": UI/UX changes
                - "performance": Performance metric comparison
        
        Returns:
            Dictionary containing:
            - difference_count: Number of differences found
            - additions: List of added components/elements
            - removals: List of removed components/elements
            - modifications: List of modified components/elements
            - impact_analysis: Analysis of changes (cost, security, performance)
            - improvements: Positive changes
            - regressions: Negative changes or concerns
            - recommendations: Suggested next steps
        """
        # Validate both images
        self._validate_image(image1_path)
        self._validate_image(image2_path)
        
        # Encode both images to base64
        image1_data = self._encode_image(image1_path)
        image2_data = self._encode_image(image2_path)
        
        # Create comparison prompt
        messages = self._create_comparison_prompt(
            image1_data,
            image2_data,
            analysis_type
        )
        
        # Call vision model
        response = await self._call_vision_model(messages)
        
        # Parse response
        result = self._parse_response(response)
        
        logger.info(
            f"Image comparison complete: {result.get('difference_count', 0)} differences found "
            f"(+{len(result.get('additions', []))}, -{len(result.get('removals', []))}, "
            f"~{len(result.get('modifications', []))})"
        )
        
        return result
    
    def _create_comparison_prompt(
        self,
        image1_data: str,
        image2_data: str,
        analysis_type: str
    ) -> List[Dict[str, Any]]:
        """Create image comparison prompt."""
        
        analysis_instructions = {
            "infrastructure_changes": """
Focus on infrastructure and architecture changes:
- Added/removed Azure resources or components
- Network topology changes (VNets, subnets, NSGs)
- Security improvements or regressions
- Cost impact of changes (added/removed resources)
- Scalability and reliability improvements
- Compliance impact
""",
            "general": """
Identify all visual differences:
- Added or removed elements
- Color or style changes
- Layout modifications
- Text changes
- Size or position differences
""",
            "ui_changes": """
Focus on UI/UX changes:
- Added/removed UI elements (buttons, forms, menus)
- Layout and navigation changes
- Color scheme and branding updates
- Accessibility improvements
- User experience impact
""",
            "performance": """
Compare performance metrics:
- Metric value changes (increases/decreases)
- Trend differences
- Anomaly changes
- Performance improvements or degradations
- Threshold violations
"""
        }
        
        specific_instructions = analysis_instructions.get(
            analysis_type,
            analysis_instructions["general"]
        )
        
        system_message = f"""You are an expert image comparison analyst.

Compare two images (BEFORE and AFTER) side-by-side and identify ALL differences.

{specific_instructions}

Provide detailed analysis:
1. **Difference Count**: Total number of changes detected
2. **Additions**: What was added in the AFTER image
3. **Removals**: What was removed from the BEFORE image
4. **Modifications**: What was changed/modified
5. **Impact Analysis**: 
   - Cost impact (if infrastructure): Dollar amount change and percentage
   - Security impact: Improvements or regressions
   - Performance impact: Better or worse
6. **Improvements**: Positive changes
7. **Regressions**: Negative changes or concerns
8. **Recommendations**: Suggested next steps

Provide response in JSON format with clear structure.
"""
        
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
                        "text": f"Compare these two images (BEFORE → AFTER) for {analysis_type}. Identify ALL differences and analyze their impact."
                    },
                    {
                        "type": "text",
                        "text": "BEFORE Image:"
                    },
                    {
                        "type": "image_url",
                        "image_url": {
                            "url": f"data:image/jpeg;base64,{image1_data}"
                        }
                    },
                    {
                        "type": "text",
                        "text": "AFTER Image:"
                    },
                    {
                        "type": "image_url",
                        "image_url": {
                            "url": f"data:image/jpeg;base64,{image2_data}"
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
        """Call the vision model for image comparison."""
        try:
            completion = self.ai_client.inference.get_chat_completions(
                model=self.config.ai_foundry_deployment,
                messages=messages,
                temperature=0.2,  # Low temperature for consistent comparison
                max_tokens=self.config.vision_model_max_tokens
            )
            
            return completion.choices[0].message.content
        
        except Exception as e:
            logger.error(f"Image comparison model call failed: {e}")
            raise RuntimeError(f"Failed to compare images: {e}")
    
    def _parse_response(self, response: str) -> Dict[str, Any]:
        """Parse image comparison response into structured format."""
        import json
        
        try:
            result = json.loads(response)
        except json.JSONDecodeError:
            # Fallback: basic structure
            result = {
                "difference_count": 0,
                "additions": [],
                "removals": [],
                "modifications": [],
                "cost_impact": {"change": "$0", "percentage": "0%"},
                "security_impact": "unknown",
                "performance_impact": "unknown",
                "improvements": [],
                "regressions": [],
                "recommendations": []
            }
        
        # Ensure required fields
        result.setdefault("difference_count", 0)
        result.setdefault("additions", [])
        result.setdefault("removals", [])
        result.setdefault("modifications", [])
        result.setdefault("cost_impact", {"change": "$0", "percentage": "0%"})
        result.setdefault("security_impact", "unknown")
        result.setdefault("performance_impact", "unknown")
        result.setdefault("improvements", [])
        result.setdefault("regressions", [])
        result.setdefault("recommendations", [])
        
        return result
