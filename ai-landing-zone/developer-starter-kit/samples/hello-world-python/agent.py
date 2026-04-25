"""
Hello World Agent - Python Implementation
Microsoft Agent Framework for Azure AI

This agent demonstrates basic conversational AI with tool calling.
"""

import os
import sys
import logging
from typing import Dict, Any, List
from dotenv import load_dotenv

# Load environment variables
load_dotenv()

# Import configuration
from config import AgentConfig, get_config

# Import tools
from tools import WeatherTool, CalculatorTool

# Configure logging
logging.basicConfig(
    level=getattr(logging, os.getenv('LOG_LEVEL', 'INFO')),
    format='%(asctime)s [%(levelname)s] %(name)s: %(message)s',
    handlers=[
        logging.StreamHandler(sys.stdout)
    ]
)
logger = logging.getLogger(__name__)


class HelloWorldAgent:
    """Simple conversational agent with tool calling capabilities"""
    
    def __init__(self, config: AgentConfig):
        """Initialize the agent with configuration"""
        self.config = config
        self.conversation_history: List[Dict[str, str]] = []
        self.tools: Dict[str, Any] = {}
        
        logger.info(f"Initializing {config.agent_name} v{config.agent_version}")
        logger.info(f"Environment: {'Local (Foundry Local)' if config.use_local else 'Cloud (Azure AI Foundry)'}")
        logger.info(f"Model: {config.model_name}")
        
        # Register tools
        self._register_tools()
        
        # Initialize tracing if enabled
        if config.enable_tracing:
            self._setup_tracing()
    
    def _register_tools(self):
        """Register available tools for the agent"""
        self.tools['weather'] = WeatherTool()
        self.tools['calculator'] = CalculatorTool()
        
        logger.info(f"Registered {len(self.tools)} tools: {', '.join(self.tools.keys())}")
    
    def _setup_tracing(self):
        """Setup Application Insights tracing"""
        try:
            from azure.monitor.opentelemetry import configure_azure_monitor
            from opentelemetry import trace
            
            connection_string = os.getenv('AZURE_APP_INSIGHTS_CONNECTION_STRING')
            if connection_string:
                configure_azure_monitor(connection_string=connection_string)
                self.tracer = trace.get_tracer(__name__)
                logger.info("Application Insights tracing enabled")
            else:
                logger.warning("AZURE_APP_INSIGHTS_CONNECTION_STRING not set, tracing disabled")
        except ImportError:
            logger.warning("Azure Monitor OpenTelemetry not installed, tracing disabled")
    
    def process_message(self, user_message: str) -> str:
        """
        Process user message and return agent response
        
        Args:
            user_message: The user's input message
            
        Returns:
            Agent's response as string
        """
        if not user_message or not user_message.strip():
            return "I didn't receive any message. How can I help you?"
        
        logger.debug(f"Processing message: {user_message[:50]}...")
        
        # Add to conversation history
        self.conversation_history.append({
            'role': 'user',
            'content': user_message
        })
        
        # Check for tool invocations
        response = self._handle_message(user_message)
        
        # Add response to history
        self.conversation_history.append({
            'role': 'assistant',
            'content': response
        })
        
        # Trim history to last 10 messages
        if len(self.conversation_history) > 10:
            self.conversation_history = self.conversation_history[-10:]
        
        logger.debug(f"Response: {response[:50]}...")
        return response
    
    def _handle_message(self, message: str) -> str:
        """Handle message with tool calling support"""
        message_lower = message.lower().strip()
        
        # Check for weather tool
        if message_lower.startswith('weather '):
            city = message[8:].strip()
            return self._call_tool('weather', city=city)
        
        # Check for calculator tool
        if message_lower.startswith('calc '):
            expression = message[5:].strip()
            return self._call_tool('calculator', expression=expression)
        
        # Check for help command
        if message_lower in ['help', '?']:
            return self._get_help_message()
        
        # Default conversational response
        return self._generate_response(message)
    
    def _call_tool(self, tool_name: str, **kwargs) -> str:
        """Call a registered tool"""
        if tool_name not in self.tools:
            return f"Tool '{tool_name}' not found. Type 'help' for available tools."
        
        try:
            tool = self.tools[tool_name]
            logger.info(f"Calling tool: {tool_name} with args: {kwargs}")
            result = tool.execute(**kwargs)
            return result
        except Exception as e:
            logger.error(f"Error calling tool {tool_name}: {e}", exc_info=True)
            return f"Sorry, I encountered an error using the {tool_name} tool: {str(e)}"
    
    def _generate_response(self, message: str) -> str:
        """Generate conversational response (simplified for demo)"""
        # In production, this would call Azure AI Foundry or Foundry Local
        # For this demo, we use simple pattern matching
        
        message_lower = message.lower()
        
        # Greetings
        if any(word in message_lower for word in ['hello', 'hi', 'hey']):
            return "Hello! I'm your AI assistant. How can I help you today?"
        
        # Farewells
        if any(word in message_lower for word in ['bye', 'goodbye', 'exit', 'quit']):
            return "Goodbye! Have a great day!"
        
        # Capabilities
        if any(word in message_lower for word in ['what can you do', 'help', 'capabilities']):
            return self._get_help_message()
        
        # Name
        if 'your name' in message_lower or 'who are you' in message_lower:
            return f"I'm {self.config.agent_name}, a demonstration AI agent built with Microsoft Agent Framework."
        
        # Default response
        return ("I'm a simple demo agent. I can help you with:\n"
                "- Weather information (try 'weather Seattle')\n"
                "- Calculations (try 'calc 25 * 4')\n"
                "Type 'help' for more information.")
    
    def _get_help_message(self) -> str:
        """Return help message with available commands"""
        return f"""
🤖 {self.config.agent_name} - Available Commands:

Conversational Commands:
  - Just type naturally to chat
  - Ask about my capabilities
  - Say hello or goodbye

Tool Commands:
  weather <city>     - Get weather information (demo)
  calc <expression>  - Calculate math expression (demo)
  help              - Show this help message
  exit              - Exit the agent

Examples:
  > weather Seattle
  > calc 15 + 27
  > What can you do?

Available Tools: {', '.join(self.tools.keys())}
"""
    
    def get_conversation_history(self) -> List[Dict[str, str]]:
        """Get the conversation history"""
        return self.conversation_history.copy()
    
    def clear_history(self):
        """Clear conversation history"""
        self.conversation_history.clear()
        logger.info("Conversation history cleared")


def main():
    """Main entry point for the agent"""
    try:
        # Load configuration
        config = get_config()
        
        # Create agent
        agent = HelloWorldAgent(config)
        
        # Print welcome message
        print("\n" + "="*60)
        print(f"🤖 {config.agent_name}")
        print(f"Environment: {'Local (Foundry Local)' if config.use_local else 'Cloud (Azure AI Foundry)'}")
        print(f"Model: {config.model_name}")
        print("="*60)
        print("\nType 'help' for available commands, 'exit' to quit.\n")
        
        # Interactive loop
        while True:
            try:
                # Get user input
                user_input = input("You: ").strip()
                
                if not user_input:
                    continue
                
                # Check for exit
                if user_input.lower() in ['exit', 'quit', 'bye']:
                    print("\nAgent: Goodbye! Have a great day!\n")
                    break
                
                # Process message
                response = agent.process_message(user_input)
                
                # Print response
                print(f"\nAgent: {response}\n")
                
            except KeyboardInterrupt:
                print("\n\nAgent: Interrupted. Goodbye!\n")
                break
            except EOFError:
                print("\n\nAgent: End of input. Goodbye!\n")
                break
    
    except Exception as e:
        logger.error(f"Fatal error: {e}", exc_info=True)
        print(f"\n❌ Error: {e}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
