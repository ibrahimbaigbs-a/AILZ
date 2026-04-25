"""
Multi-Modal Agent - Vision-enabled AI assistant
"""

import asyncio
import logging
import sys
from typing import Dict, Any
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient
from agent_framework_azure_ai import setup_observability

from config import AgentConfig
from tools.image_analysis_tool import ImageAnalysisTool
from tools.diagram_analysis_tool import DiagramAnalysisTool
from tools.ocr_tool import OCRTool
from tools.chart_analysis_tool import ChartAnalysisTool
from tools.compare_images_tool import CompareImagesTool

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class MultiModalAgent:
    """
    Multi-Modal Agent with vision capabilities.
    
    Features:
    - General image analysis and understanding
    - Architecture diagram review with security analysis
    - Document OCR and text extraction
    - Chart and graph analysis
    - Image comparison and difference detection
    """
    
    def __init__(self, config: AgentConfig):
        """Initialize the multi-modal agent."""
        self.config = config
        
        # Initialize Azure credential
        self.credential = DefaultAzureCredential()
        
        # Initialize AI Project Client
        self.ai_client = AIProjectClient(
            endpoint=config.ai_foundry_endpoint,
            credential=self.credential
        )
        
        # Initialize vision analysis tools
        self.image_tool = ImageAnalysisTool(config, self.credential, self.ai_client)
        self.diagram_tool = DiagramAnalysisTool(config, self.credential, self.ai_client)
        self.ocr_tool = OCRTool(config, self.credential, self.ai_client)
        self.chart_tool = ChartAnalysisTool(config, self.credential, self.ai_client)
        self.compare_tool = CompareImagesTool(config, self.credential, self.ai_client)
        
        # Setup Application Insights telemetry
        if config.app_insights_connection_string:
            setup_observability(config.app_insights_connection_string)
            logger.info("✅ Application Insights telemetry enabled")
    
    async def run(self):
        """Run the agent in interactive mode."""
        print("\n" + "="*80)
        print("🖼️  MULTI-MODAL AGENT - Vision-Enabled AI Assistant")
        print("="*80)
        print("\nAvailable Commands:")
        print("  analyze <image_path>           - General image analysis")
        print("  analyze-diagram <image_path>   - Architecture diagram review with security")
        print("  ocr <image_path>               - Extract text from image")
        print("  analyze-chart <image_path>     - Analyze charts and graphs")
        print("  compare-images <img1> <img2>   - Compare two images")
        print("  help                           - Show this help message")
        print("  exit                           - Exit the agent")
        print("\nType a command to get started!")
        print("="*80 + "\n")
        
        while True:
            try:
                # Get user input
                user_input = input("> ").strip()
                
                if not user_input:
                    continue
                
                # Parse command
                parts = user_input.split()
                command = parts[0].lower()
                args = parts[1:] if len(parts) > 1 else []
                
                # Handle commands
                if command == "exit":
                    print("\n👋 Goodbye!")
                    break
                
                elif command == "help":
                    print(self._get_help_message())
                
                elif command == "analyze":
                    if not args:
                        print("❌ Error: Please provide an image path")
                        continue
                    await self.analyze_image(args[0])
                
                elif command == "analyze-diagram":
                    if not args:
                        print("❌ Error: Please provide an image path")
                        continue
                    await self.analyze_diagram(args[0])
                
                elif command == "ocr":
                    if not args:
                        print("❌ Error: Please provide an image path")
                        continue
                    await self.extract_text(args[0])
                
                elif command == "analyze-chart":
                    if not args:
                        print("❌ Error: Please provide an image path")
                        continue
                    await self.analyze_chart(args[0])
                
                elif command == "compare-images":
                    if len(args) < 2:
                        print("❌ Error: Please provide two image paths")
                        continue
                    await self.compare_images(args[0], args[1])
                
                else:
                    print(f"❌ Unknown command: {command}")
                    print("Type 'help' to see available commands")
            
            except KeyboardInterrupt:
                print("\n\n👋 Goodbye!")
                break
            
            except Exception as e:
                logger.error(f"Error processing command: {e}")
                print(f"\n❌ Error: {e}")
                print("\n💡 Troubleshooting:")
                print("  - Verify image path is correct")
                print("  - Ensure image format is supported (png, jpg, jpeg, gif, bmp, tiff)")
                print("  - Check image size is under 20 MB")
                print("  - Verify Azure AI Foundry endpoint is accessible")
    
    async def analyze_image(self, image_path: str) -> Dict[str, Any]:
        """Analyze an image with general-purpose vision model."""
        print(f"\n🖼️  Analyzing image: {image_path}")
        print("⏳ Processing...")
        
        result = await self.image_tool.execute(image_path)
        
        print("\n✅ Analysis Complete")
        print(f"\n📋 Description:\n{result.get('description', 'N/A')}")
        
        if result.get('objects'):
            print(f"\n🎯 Objects Detected ({len(result['objects'])}):")
            for obj in result['objects'][:10]:  # Show top 10
                print(f"  - {obj.get('name', 'Unknown')} (confidence: {obj.get('confidence', 0):.0%})")
        
        if result.get('tags'):
            print(f"\n🏷️  Tags: {', '.join(result['tags'][:15])}")
        
        return result
    
    async def analyze_diagram(self, image_path: str) -> Dict[str, Any]:
        """Analyze an architecture diagram with security review."""
        print(f"\n🏗️  Analyzing architecture diagram: {image_path}")
        print("⏳ Processing (this may take 30-60 seconds)...")
        
        result = await self.diagram_tool.execute(
            image_path,
            include_security_review=self.config.enable_security_review,
            include_cost_estimate=True
        )
        
        print("\n✅ Architecture Analysis Complete")
        print(f"\n📋 Diagram Type: {result.get('diagram_type', 'Unknown')}")
        
        if result.get('components'):
            print(f"\n🏗️  Components Identified ({len(result['components'])}):")
            for comp in result['components'][:15]:  # Show top 15
                print(f"  - {comp.get('name', 'Unknown')} ({comp.get('type', 'unknown')})")
        
        if result.get('security_findings'):
            print(f"\n🔐 Security Review ({len(result['security_findings'])} findings):")
            for finding in result['security_findings']:
                severity = finding.get('severity', 'unknown').upper()
                issue = finding.get('issue', 'Unknown issue')
                print(f"  ⚠️  {severity}: {issue}")
        
        if result.get('cost_estimate'):
            cost = result['cost_estimate']
            print(f"\n💰 Cost Estimate: ${cost.get('total_monthly', 0):,.2f}/month")
        
        if result.get('recommendations'):
            print(f"\n📊 Recommendations ({len(result['recommendations'])}):")
            for rec in result['recommendations'][:5]:  # Show top 5
                print(f"  ✅ {rec}")
        
        return result
    
    async def extract_text(self, image_path: str) -> Dict[str, Any]:
        """Extract text from an image using OCR."""
        print(f"\n📄 Extracting text from: {image_path}")
        print("⏳ Processing...")
        
        result = await self.ocr_tool.execute(
            image_path,
            extract_structured_data=True
        )
        
        print("\n✅ OCR Extraction Complete")
        print(f"\n📄 Text Extracted (confidence: {result.get('confidence', 0):.0%}):")
        print("---")
        print(result.get('text', 'No text found'))
        print("---")
        
        if result.get('structured_data'):
            print(f"\n📊 Structured Data Extracted:")
            import json
            print(json.dumps(result['structured_data'], indent=2))
        
        return result
    
    async def analyze_chart(self, image_path: str) -> Dict[str, Any]:
        """Analyze a chart or graph."""
        print(f"\n📊 Analyzing chart: {image_path}")
        print("⏳ Processing...")
        
        result = await self.chart_tool.execute(
            image_path,
            detect_anomalies=self.config.detect_anomalies
        )
        
        print("\n✅ Chart Analysis Complete")
        print(f"\n📊 Chart Type: {result.get('chart_type', 'Unknown')}")
        print(f"📈 Title: {result.get('title', 'N/A')}")
        
        if result.get('data_insights'):
            insights = result['data_insights']
            print(f"\n📉 Data Insights:")
            print(f"  - Metric: {insights.get('metric', 'N/A')}")
            print(f"  - Average: {insights.get('average', 'N/A')}")
            print(f"  - Min: {insights.get('min', 'N/A')}")
            print(f"  - Max: {insights.get('max', 'N/A')}")
            print(f"  - Trend: {insights.get('trend', 'N/A')}")
        
        if result.get('anomalies'):
            print(f"\n🔍 Anomalies Detected ({len(result['anomalies'])}):")
            for anomaly in result['anomalies']:
                print(f"  ⚠️  {anomaly.get('timestamp', 'Unknown')}: {anomaly.get('description', 'N/A')}")
        
        if result.get('recommendations'):
            print(f"\n💡 Recommendations:")
            for rec in result['recommendations']:
                print(f"  - {rec}")
        
        return result
    
    async def compare_images(self, image1_path: str, image2_path: str) -> Dict[str, Any]:
        """Compare two images side-by-side."""
        print(f"\n🔍 Comparing images:")
        print(f"  📷 Image 1: {image1_path}")
        print(f"  📷 Image 2: {image2_path}")
        print("⏳ Processing...")
        
        result = await self.compare_tool.execute(
            image1_path,
            image2_path,
            analysis_type="infrastructure_changes"
        )
        
        print("\n✅ Image Comparison Complete")
        print(f"\n🔍 Differences Found: {result.get('difference_count', 0)} changes")
        
        if result.get('additions'):
            print(f"\n➕ Added Components ({len(result['additions'])}):")
            for item in result['additions']:
                print(f"  ✅ {item}")
        
        if result.get('removals'):
            print(f"\n➖ Removed Components ({len(result['removals'])}):")
            for item in result['removals']:
                print(f"  ❌ {item}")
        
        if result.get('cost_impact'):
            impact = result['cost_impact']
            print(f"\n💰 Cost Impact: {impact.get('change', 'N/A')} ({impact.get('percentage', 'N/A')})")
        
        if result.get('improvements'):
            print(f"\n📊 Improvements:")
            for improvement in result['improvements']:
                print(f"  ✅ {improvement}")
        
        return result
    
    def _get_help_message(self) -> str:
        """Get help message with available commands."""
        return """
🖼️  MULTI-MODAL AGENT - Available Commands:

General Analysis:
  analyze <image_path>
    - Analyze any image with general-purpose vision model
    - Example: analyze examples/photo.png

Architecture Review:
  analyze-diagram <image_path>
    - Analyze architecture diagrams with security review
    - Includes: component identification, data flows, security findings, cost estimate
    - Example: analyze-diagram examples/azure_architecture.png

Text Extraction:
  ocr <image_path>
    - Extract text from scanned documents and images
    - Preserves layout and formatting
    - Extracts structured data (invoices, forms, tables)
    - Example: ocr examples/scanned_invoice.png

Chart Analysis:
  analyze-chart <image_path>
    - Analyze charts, graphs, and data visualizations
    - Detects anomalies and trends
    - Example: analyze-chart examples/performance_graph.png

Image Comparison:
  compare-images <image1_path> <image2_path>
    - Compare two images side-by-side
    - Identifies additions, removals, and changes
    - Calculates impact (cost, security, improvements)
    - Example: compare-images before.png after.png

Other:
  help  - Show this help message
  exit  - Exit the agent

Tips:
- Supported formats: PNG, JPG, JPEG, GIF, BMP, TIFF
- Maximum image size: 20 MB (configurable in .env)
- Use high-resolution images for better OCR accuracy
- Architecture diagrams work best with clear labels and annotations
"""


async def main():
    """Main entry point for the agent."""
    try:
        # Load configuration
        config = AgentConfig.from_env()
        
        # Create and run agent
        agent = MultiModalAgent(config)
        await agent.run()
    
    except ValueError as e:
        logger.error(f"Configuration error: {e}")
        print(f"\n❌ Configuration Error: {e}")
        print("\n💡 Troubleshooting:")
        print("  1. Create a .env file from .env.example")
        print("  2. Set AZURE_AI_FOUNDRY_ENDPOINT to your AI Foundry project endpoint")
        print("  3. Set AZURE_AI_FOUNDRY_DEPLOYMENT to your vision model deployment name")
        print("  4. Run 'az login' to authenticate with Azure")
        sys.exit(1)
    
    except Exception as e:
        logger.error(f"Failed to start agent: {e}")
        print(f"\n❌ Error: {e}")
        print("\n💡 Troubleshooting:")
        print("  - Verify Azure AI Foundry endpoint is correct")
        print("  - Ensure vision model deployment exists (gpt-4o or gpt-5.1)")
        print("  - Check Azure CLI authentication: az account show")
        print("  - Verify network connectivity to Azure services")
        sys.exit(1)


if __name__ == "__main__":
    asyncio.run(main())
