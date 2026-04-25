"""
Unit tests for HelloWorldAgent
"""

import pytest
import os
from unittest.mock import Mock, patch
from agent import HelloWorldAgent
from config import AgentConfig


@pytest.fixture
def test_config():
    """Create test configuration"""
    return AgentConfig(
        agent_name="TestAgent",
        agent_version="1.0.0-test",
        use_local=True,
        model_name="qwen2.5-0.5b",
        endpoint="http://localhost:8080",
        api_key=None,
        deployment_name=None,
        temperature=0.7,
        max_tokens=1000,
        log_level="INFO",
        enable_tracing=False,
        app_insights_connection_string=None
    )


@pytest.fixture
def agent(test_config):
    """Create HelloWorldAgent instance"""
    return HelloWorldAgent(test_config)


class TestAgentInitialization:
    """Test agent initialization"""
    
    def test_agent_initialization(self, agent, test_config):
        """Test that agent initializes correctly"""
        assert agent.config == test_config
        assert agent.conversation_history == []
        assert len(agent.tools) > 0
    
    def test_tools_registered(self, agent):
        """Test that tools are registered"""
        assert 'weather' in agent.tools
        assert 'calculator' in agent.tools
    
    def test_local_mode(self, agent):
        """Test agent in local mode"""
        assert agent.config.use_local is True
        assert agent.config.endpoint == "http://localhost:8080"


class TestMessageProcessing:
    """Test message processing"""
    
    def test_process_message_empty(self, agent):
        """Test processing empty message"""
        response = agent.process_message("")
        assert "didn't receive" in response.lower()
    
    def test_process_message_greeting(self, agent):
        """Test greeting message"""
        response = agent.process_message("Hello")
        assert "hello" in response.lower() or "hi" in response.lower()
    
    def test_process_message_help(self, agent):
        """Test help command"""
        response = agent.process_message("help")
        assert "commands" in response.lower() or "tool" in response.lower()
    
    def test_process_message_name(self, agent):
        """Test asking agent name"""
        response = agent.process_message("What is your name?")
        assert agent.config.agent_name in response


class TestConversationHistory:
    """Test conversation history management"""
    
    def test_history_empty_initially(self, agent):
        """Test that history is empty initially"""
        assert len(agent.get_conversation_history()) == 0
    
    def test_history_adds_messages(self, agent):
        """Test that messages are added to history"""
        agent.process_message("Hello")
        history = agent.get_conversation_history()
        assert len(history) == 2  # User message + agent response
        assert history[0]['role'] == 'user'
        assert history[1]['role'] == 'assistant'
    
    def test_history_trimming(self, agent):
        """Test that history is trimmed to last 10 messages"""
        for i in range(15):
            agent.process_message(f"Message {i}")
        
        history = agent.get_conversation_history()
        assert len(history) <= 10
    
    def test_clear_history(self, agent):
        """Test clearing conversation history"""
        agent.process_message("Hello")
        agent.clear_history()
        assert len(agent.get_conversation_history()) == 0


class TestToolCalling:
    """Test tool calling functionality"""
    
    def test_weather_tool_call(self, agent):
        """Test calling weather tool"""
        response = agent.process_message("weather Seattle")
        assert "seattle" in response.lower()
        assert "weather" in response.lower()
    
    def test_calculator_tool_call(self, agent):
        """Test calling calculator tool"""
        response = agent.process_message("calc 25 + 75")
        assert "100" in response or "result" in response.lower()
    
    def test_invalid_tool(self, agent):
        """Test calling non-existent tool"""
        response = agent._call_tool("nonexistent", arg="test")
        assert "not found" in response.lower()


class TestErrorHandling:
    """Test error handling"""
    
    def test_tool_execution_error(self, agent):
        """Test handling of tool execution errors"""
        # Calculator with invalid expression
        response = agent.process_message("calc invalid_expression")
        assert "error" in response.lower()
    
    def test_none_message(self, agent):
        """Test handling of None message"""
        response = agent.process_message(None)
        assert "didn't receive" in response.lower()


@pytest.mark.integration
class TestIntegration:
    """Integration tests"""
    
    def test_full_conversation_flow(self, agent):
        """Test a full conversation flow"""
        # Greeting
        response1 = agent.process_message("Hello")
        assert len(response1) > 0
        
        # Weather query
        response2 = agent.process_message("weather New York")
        assert "new york" in response2.lower()
        
        # Calculation
        response3 = agent.process_message("calc 10 * 5")
        assert "50" in response3 or "result" in response3.lower()
        
        # Help
        response4 = agent.process_message("help")
        assert "command" in response4.lower()
        
        # Check history
        history = agent.get_conversation_history()
        assert len(history) == 8  # 4 user messages + 4 agent responses


@pytest.mark.azure
class TestAzureMode:
    """Tests for Azure AI Foundry mode"""
    
    @pytest.fixture
    def azure_config(self):
        """Create Azure configuration"""
        return AgentConfig(
            agent_name="TestAgent",
            agent_version="1.0.0-test",
            use_local=False,
            model_name="gpt-4o-deployment",
            endpoint="https://test.services.ai.azure.com",
            api_key="test-api-key",
            deployment_name="gpt-4o-deployment",
            temperature=0.7,
            max_tokens=4000,
            log_level="INFO",
            enable_tracing=False,
            app_insights_connection_string=None
        )
    
    def test_azure_initialization(self, azure_config):
        """Test agent initialization in Azure mode"""
        agent = HelloWorldAgent(azure_config)
        assert agent.config.use_local is False
        assert agent.config.endpoint.startswith("https://")
        assert agent.config.api_key is not None
