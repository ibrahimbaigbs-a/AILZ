"""
Pytest fixtures for multi-agent orchestration tests.
"""

import pytest
from agents.research_agent import ResearchAgent
from agents.writing_agent import WritingAgent
from agents.editor_agent import EditorAgent
from agents.translator_agent import TranslatorAgent
from agents.customer_support_agent import CustomerSupportAgent
from agents.escalation_agent import EscalationAgent


@pytest.fixture
def mock_research_agent():
    """Create mock research agent for testing."""
    return ResearchAgent(name="test_researcher", max_results=3)


@pytest.fixture
def mock_writing_agent():
    """Create mock writing agent for testing."""
    return WritingAgent(name="test_writer", max_words=100)


@pytest.fixture
def mock_editor_agent():
    """Create mock editor agent for testing."""
    return EditorAgent(name="test_editor")


@pytest.fixture
def mock_translator_agent():
    """Create mock translator agent for testing."""
    return TranslatorAgent(name="test_translator", target_language="Spanish")


@pytest.fixture
def mock_support_agent():
    """Create mock support agent for testing."""
    return CustomerSupportAgent(name="test_support")


@pytest.fixture
def mock_escalation_agent():
    """Create mock escalation agent for testing."""
    return EscalationAgent(name="test_escalation", max_refund_amount=50.00)


@pytest.fixture
def sample_research_input():
    """Sample input for research agent."""
    return {"topic": "Test Topic", "query": "Test query"}


@pytest.fixture
def sample_writing_input():
    """Sample input for writing agent."""
    return {
        "research_data": ["Finding 1", "Finding 2", "Finding 3"],
        "requirements": "Write test article"
    }


@pytest.fixture
def sample_support_query():
    """Sample customer support query."""
    return {
        "query": "How do I reset my password?",
        "customer_context": {"account_id": "TEST123"}
    }
