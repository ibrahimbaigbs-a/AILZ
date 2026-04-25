"""
Chart and graph analysis tool
"""

import base64
import logging
from pathlib import Path
from typing import Dict, Any, List
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient

logger = logging.getLogger(__name__)


class ChartAnalysisTool:
    """
    Chart and graph analysis tool.
    
    Features:
    - Chart type identification (line, bar, pie, scatter, etc.)
    - Data extraction from charts
    - Trend analysis
    - Anomaly detection
    - Performance insights and recommendations
    """
    
    def __init__(self, config, credential: DefaultAzureCredential, ai_client: AIProjectClient):
        """Initialize the chart analysis tool."""
        self.config = config
        self.credential = credential
        self.ai_client = ai_client
    
    async def execute(
        self,
        image_path: str,
        detect_anomalies: bool = True
    ) -> Dict[str, Any]:
        """
        Analyze a chart or graph.
        
        Args:
            image_path: Path to the chart image
            detect_anomalies: Whether to detect anomalies in the data
        
        Returns:
            Dictionary containing:
            - chart_type: Type of chart (line, bar, pie, scatter, etc.)
            - title: Chart title
            - axes: X and Y axis labels and ranges
            - data_series: Extracted data points
            - data_insights: Statistical analysis (average, min, max, trend)
            - anomalies: Detected anomalies (if enabled)
            - recommendations: Performance improvement recommendations
        """
        # Validate image
        self._validate_image(image_path)
        
        # Encode image to base64
        image_data = self._encode_image(image_path)
        
        # Create analysis prompt
        messages = self._create_analysis_prompt(image_data, detect_anomalies)
        
        # Call vision model
        response = await self._call_vision_model(messages)
        
        # Parse response
        result = self._parse_response(response)
        
        logger.info(
            f"Chart analysis complete: {result.get('chart_type', 'unknown')} chart, "
            f"{len(result.get('anomalies', []))} anomalies detected"
        )
        
        return result
    
    def _create_analysis_prompt(
        self,
        image_data: str,
        detect_anomalies: bool
    ) -> List[Dict[str, Any]]:
        """Create chart analysis prompt."""
        
        anomaly_threshold = self.config.anomaly_threshold
        
        system_message = """You are an expert data analyst specializing in chart and graph interpretation.

Analyze charts and graphs to extract:
1. **Chart Type**: Identify the type (line chart, bar chart, pie chart, scatter plot, etc.)
2. **Title and Labels**: Extract chart title, axis labels, legends
3. **Data Extraction**: Extract data points/values from the chart
4. **Statistical Insights**: Calculate:
   - Average/mean values
   - Minimum and maximum values
   - Trend direction (increasing, decreasing, stable, fluctuating)
   - Growth rate or percentage change (if time series)
"""

        if detect_anomalies:
            system_message += f"""
5. **Anomaly Detection**: Identify unusual data points:
   - Values exceeding {anomaly_threshold} standard deviations from mean
   - Sudden spikes or drops
   - Unexpected patterns or outliers
   - Timestamp and description for each anomaly
"""

        system_message += """
6. **Recommendations**: Provide insights:
   - Performance interpretation (good/bad/concerning)
   - Action items based on trends
   - Areas requiring attention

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
                        "text": "Analyze this chart comprehensively. Extract all data points, identify trends, detect anomalies, and provide actionable recommendations."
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
        """Call the vision model for chart analysis."""
        try:
            completion = self.ai_client.inference.get_chat_completions(
                model=self.config.ai_foundry_deployment,
                messages=messages,
                temperature=0.2,  # Low temperature for consistent data extraction
                max_tokens=self.config.vision_model_max_tokens
            )
            
            return completion.choices[0].message.content
        
        except Exception as e:
            logger.error(f"Chart analysis model call failed: {e}")
            raise RuntimeError(f"Failed to analyze chart: {e}")
    
    def _parse_response(self, response: str) -> Dict[str, Any]:
        """Parse chart analysis response into structured format."""
        import json
        
        try:
            result = json.loads(response)
        except json.JSONDecodeError:
            # Fallback: basic structure
            result = {
                "chart_type": "unknown",
                "title": "Unknown",
                "axes": {},
                "data_series": [],
                "data_insights": {},
                "anomalies": [],
                "recommendations": []
            }
        
        # Ensure required fields
        result.setdefault("chart_type", "unknown")
        result.setdefault("title", "Unknown")
        result.setdefault("axes", {})
        result.setdefault("data_series", [])
        result.setdefault("data_insights", {})
        result.setdefault("anomalies", [])
        result.setdefault("recommendations", [])
        
        # Validate anomaly structure
        for anomaly in result.get("anomalies", []):
            anomaly.setdefault("timestamp", "unknown")
            anomaly.setdefault("value", 0)
            anomaly.setdefault("description", "Unknown anomaly")
            anomaly.setdefault("severity", "medium")
        
        return result
