"""
File Upload Agent - Main agent implementation

This agent handles file uploads to Azure Blob Storage with AI-powered analysis.
"""

import os
import logging
from typing import Dict, Any, Optional
from dotenv import load_dotenv
from azure.identity import DefaultAzureCredential
from agent_framework_azure_ai import AzureAIAgent, setup_observability

from tools.upload_tool import UploadTool
from tools.download_tool import DownloadTool
from tools.analyze_tool import AnalyzeTool
from tools.search_tool import SearchTool
from tools.list_tool import ListTool
from config import AgentConfig

# Load environment variables
load_dotenv()

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Setup observability (Application Insights integration)
setup_observability()


class FileUploadAgent:
    """
    File Upload Agent with Azure Blob Storage integration.
    
    Features:
    - Upload files to Azure Blob Storage
    - Analyze files with multi-modal AI
    - Index files in Azure AI Search
    - Download and retrieve files
    - Search files semantically
    """
    
    def __init__(self, config: Optional[AgentConfig] = None):
        """Initialize the File Upload Agent."""
        self.config = config or AgentConfig.from_env()
        self.credential = DefaultAzureCredential()
        
        # Initialize tools
        self.upload_tool = UploadTool(self.config, self.credential)
        self.download_tool = DownloadTool(self.config, self.credential)
        self.analyze_tool = AnalyzeTool(self.config, self.credential)
        self.search_tool = SearchTool(self.config, self.credential)
        self.list_tool = ListTool(self.config, self.credential)
        
        # Register tools with agent
        self.tools = [
            self.upload_tool,
            self.download_tool,
            self.analyze_tool,
            self.search_tool,
            self.list_tool
        ]
        
        # Initialize AI agent
        self.agent = AzureAIAgent(
            name="file-upload-agent",
            description="AI agent for file upload, analysis, and search with Azure Blob Storage",
            endpoint=self.config.ai_foundry_endpoint,
            deployment=self.config.ai_foundry_deployment,
            credential=self.credential,
            instructions=self._get_instructions(),
            tools=self.tools,
            enable_observability=True
        )
        
        logger.info(f"🚀 File Upload Agent initialized with {len(self.tools)} tools")
    
    def _get_instructions(self) -> str:
        """Get agent instructions."""
        return """You are a file management assistant that helps users upload, analyze, and search files.

Your capabilities:
1. Upload files to Azure Blob Storage
2. Analyze files with multi-modal AI (text + vision)
3. Extract key information from documents (invoices, contracts, reports)
4. Index files in Azure AI Search for semantic search
5. Download files by name or search query
6. List files with filters

When a user uploads a file:
1. Upload it to Azure Blob Storage
2. Analyze it with AI to extract key information
3. Index it in Azure AI Search (if configured)
4. Return a summary with URL, size, and analysis results

When a user searches:
1. Use semantic search to find relevant files
2. Return results with filename, score, and metadata

Be helpful, concise, and always confirm successful operations.
If an error occurs, explain clearly and suggest solutions.
"""
    
    def run(self):
        """Run the agent in interactive mode."""
        print("🤖 File Upload Agent")
        print("=" * 50)
        print("Commands:")
        print("  upload <filename>    - Upload and analyze a file")
        print("  search <query>       - Search files semantically")
        print("  list [filter]        - List all files (optional filter)")
        print("  download <filename>  - Download a file")
        print("  help                 - Show this help message")
        print("  exit                 - Exit the agent")
        print("=" * 50)
        print()
        
        while True:
            try:
                user_input = input("You: ").strip()
                
                if not user_input:
                    continue
                
                if user_input.lower() == "exit":
                    print("Agent: Goodbye! 👋")
                    break
                
                if user_input.lower() == "help":
                    print(self._get_help_message())
                    continue
                
                # Process with AI agent
                response = self.agent.run(user_input)
                
                print(f"Agent: {response}")
                print()
                
            except KeyboardInterrupt:
                print("\nAgent: Interrupted. Goodbye! 👋")
                break
            except Exception as e:
                logger.error(f"Error processing request: {e}")
                print(f"Agent: ❌ Error: {str(e)}")
                print()
    
    def _get_help_message(self) -> str:
        """Get help message."""
        return """Available commands:
  upload <filename>    - Upload and analyze a file
  search <query>       - Search files semantically
  list [filter]        - List all files (optional filter)
  download <filename>  - Download a file
  help                 - Show this help message
  exit                 - Exit the agent

Examples:
  upload invoice.pdf
  search invoices from November
  list invoices
  download report.docx
"""
    
    async def upload_file(self, file_path: str) -> Dict[str, Any]:
        """
        Upload a file and analyze it.
        
        Args:
            file_path: Path to the file to upload
            
        Returns:
            Dictionary with upload results and analysis
        """
        try:
            # Upload file
            upload_result = await self.upload_tool.execute(file_path=file_path)
            
            # Analyze file
            analysis_result = await self.analyze_tool.execute(
                blob_url=upload_result['url']
            )
            
            # Index in search (if configured)
            if self.config.search_endpoint:
                await self.search_tool.index_document(
                    filename=upload_result['filename'],
                    content=analysis_result.get('extracted_text', ''),
                    metadata=analysis_result.get('metadata', {})
                )
            
            return {
                **upload_result,
                'analysis': analysis_result
            }
        
        except Exception as e:
            logger.error(f"Upload failed: {e}")
            raise
    
    async def search_files(self, query: str, top: int = 5) -> list:
        """
        Search files semantically.
        
        Args:
            query: Search query
            top: Number of results to return
            
        Returns:
            List of matching files
        """
        return await self.search_tool.execute(query=query, top=top)
    
    async def download_file(self, filename: str, destination: Optional[str] = None) -> str:
        """
        Download a file from storage.
        
        Args:
            filename: Name of the file to download
            destination: Local destination path (optional)
            
        Returns:
            Path to downloaded file
        """
        return await self.download_tool.execute(
            filename=filename,
            destination=destination
        )


def main():
    """Main entry point."""
    try:
        agent = FileUploadAgent()
        agent.run()
    except Exception as e:
        logger.error(f"Agent failed to start: {e}")
        print(f"❌ Error: {str(e)}")
        print("\n💡 Troubleshooting:")
        print("1. Check your .env file has all required variables")
        print("2. Verify Azure credentials with: az login")
        print("3. Ensure you have the required Azure roles:")
        print("   - Storage Blob Data Contributor")
        print("   - Cognitive Services OpenAI User")
        print("   - Search Index Data Contributor (if using AI Search)")


if __name__ == "__main__":
    main()
