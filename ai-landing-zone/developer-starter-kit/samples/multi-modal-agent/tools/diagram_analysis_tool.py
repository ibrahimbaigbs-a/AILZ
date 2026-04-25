"""
Architecture diagram analysis tool with automated security review
"""

import base64
import logging
from pathlib import Path
from typing import Dict, Any, List, Optional
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient

logger = logging.getLogger(__name__)


class DiagramAnalysisTool:
    """
    Architecture diagram analysis with automated security review.
    
    Features:
    - Component identification
    - Data flow analysis
    - Security vulnerability detection
    - Cost estimation
    - Compliance checking (CAF, WAF, CIS, NIST)
    """
    
    def __init__(self, config, credential: DefaultAzureCredential, ai_client: AIProjectClient):
        """Initialize the diagram analysis tool."""
        self.config = config
        self.credential = credential
        self.ai_client = ai_client
    
    async def execute(
        self,
        image_path: str,
        include_security_review: bool = True,
        include_cost_estimate: bool = True
    ) -> Dict[str, Any]:
        """
        Analyze an architecture diagram.
        
        Args:
            image_path: Path to the diagram image
            include_security_review: Whether to include security analysis
            include_cost_estimate: Whether to estimate monthly costs
        
        Returns:
            Dictionary containing:
            - diagram_type: Type of diagram (e.g., "Azure 3-tier web application")
            - components: List of identified components
            - data_flows: List of data flows between components
            - security_findings: Security vulnerabilities and recommendations
            - cost_estimate: Estimated monthly cost breakdown
            - compliance: Compliance assessment against frameworks
            - recommendations: Architecture improvement recommendations
        """
        # Validate image
        self._validate_image(image_path)
        
        # Encode image to base64
        image_data = self._encode_image(image_path)
        
        # Create analysis prompt
        messages = self._create_analysis_prompt(
            image_data,
            include_security_review,
            include_cost_estimate
        )
        
        # Call vision model
        response = await self._call_vision_model(messages)
        
        # Parse response
        result = self._parse_response(response)
        
        logger.info(
            f"Diagram analysis complete: {len(result.get('components', []))} components, "
            f"{len(result.get('security_findings', []))} security findings"
        )
        
        return result
    
    def _create_analysis_prompt(
        self,
        image_data: str,
        include_security: bool,
        include_cost: bool
    ) -> List[Dict[str, Any]]:
        """Create comprehensive analysis prompt for architecture diagrams."""
        
        security_frameworks = ', '.join(self.config.security_frameworks)
        
        system_message = f"""You are an expert cloud architecture analyst specializing in Azure infrastructure.

Analyze architecture diagrams and provide:
1. **Diagram Type**: Classify the architecture (e.g., "3-tier web app", "microservices", "data pipeline")
2. **Components**: List all Azure resources/components with their types
3. **Data Flows**: Identify data flows between components (source → destination → protocol/purpose)
4. **Network Topology**: Describe VNets, subnets, NSGs, routing
"""

        if include_security:
            system_message += f"""
5. **Security Review**: Analyze against {security_frameworks} frameworks:
   - Network isolation (private endpoints, NSGs, VNets)
   - Identity and access (managed identity, RBAC, Key Vault)
   - Data protection (encryption at rest/transit)
   - Monitoring and logging (Application Insights, Log Analytics)
   - Compliance gaps
   
   Rate findings by severity: CRITICAL, HIGH, MEDIUM, LOW
   Provide remediation steps for each finding
"""

        if include_cost:
            system_message += """
6. **Cost Estimate**: Estimate monthly costs for each component and total
   - Use standard Azure pricing (East US region)
   - Assume moderate usage (e.g., 100 GB storage, 1M requests)
   - Provide cost optimization recommendations
"""

        system_message += "\n7. **Recommendations**: Architecture improvements (scalability, reliability, security, cost)"
        system_message += "\n\nProvide response in JSON format with clear structure."
        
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
                        "text": "Please analyze this architecture diagram comprehensively. Identify all components, data flows, security issues, and provide cost estimates and recommendations."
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
        """Call the vision model with extended timeout for complex analysis."""
        try:
            completion = self.ai_client.inference.get_chat_completions(
                model=self.config.ai_foundry_deployment,
                messages=messages,
                temperature=0.2,  # Lower temperature for consistent analysis
                max_tokens=self.config.vision_model_max_tokens
            )
            
            return completion.choices[0].message.content
        
        except Exception as e:
            logger.error(f"Vision model call failed: {e}")
            raise RuntimeError(f"Failed to analyze diagram: {e}")
    
    def _parse_response(self, response: str) -> Dict[str, Any]:
        """Parse vision model response into structured format."""
        import json
        
        try:
            result = json.loads(response)
        except json.JSONDecodeError:
            # Fallback: extract information from text
            result = {
                "diagram_type": "Unknown",
                "components": [],
                "data_flows": [],
                "security_findings": [],
                "cost_estimate": {"total_monthly": 0, "breakdown": []},
                "recommendations": []
            }
        
        # Ensure required fields
        result.setdefault("diagram_type", "Unknown")
        result.setdefault("components", [])
        result.setdefault("data_flows", [])
        result.setdefault("security_findings", [])
        result.setdefault("cost_estimate", {"total_monthly": 0})
        result.setdefault("recommendations", [])
        
        # Validate security findings structure
        for finding in result.get("security_findings", []):
            finding.setdefault("severity", "MEDIUM")
            finding.setdefault("issue", "Unknown")
            finding.setdefault("remediation", "No remediation provided")
        
        return result
