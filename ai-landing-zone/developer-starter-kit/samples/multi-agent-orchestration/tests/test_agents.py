"""
Unit tests for agent implementations.
"""

import pytest
from agents.research_agent import ResearchAgent
from agents.writing_agent import WritingAgent
from agents.translator_agent import TranslatorAgent


@pytest.mark.asyncio
async def test_research_agent_returns_findings(mock_research_agent):
    """Test research agent returns structured findings."""
    result = await mock_research_agent.run(query="AI trends")
    
    assert result is not None
    assert hasattr(result, 'findings')
    assert len(result.findings) > 0
    assert hasattr(result, 'sources')
    assert hasattr(result, 'confidence')


@pytest.mark.asyncio
async def test_writing_agent_generates_content(mock_writing_agent):
    """Test writing agent generates content."""
    result = await mock_writing_agent.run(
        research_data=["Finding 1", "Finding 2"],
        requirements="Create article"
    )
    
    assert result is not None
    assert hasattr(result, 'content')
    assert len(result.content) > 0
    assert hasattr(result, 'word_count')


@pytest.mark.asyncio
async def test_translator_agent_translates_text(mock_translator_agent):
    """Test translator agent translates text."""
    result = await mock_translator_agent.run(text="Hello world")
    
    assert result is not None
    assert hasattr(result, 'translated_text')
    assert result.target_language == "Spanish"
    assert hasattr(result, 'confidence')


@pytest.mark.asyncio
async def test_support_agent_handles_basic_query(mock_support_agent):
    """Test support agent handles basic queries."""
    result = await mock_support_agent.run(
        query="How do I reset my password?"
    )
    
    assert result is not None
    assert hasattr(result, 'answer')
    assert isinstance(result.needs_escalation, bool)


@pytest.mark.asyncio
async def test_support_agent_detects_escalation(mock_support_agent):
    """Test support agent detects escalation keywords."""
    result = await mock_support_agent.run(
        query="I want a refund immediately"
    )
    
    assert result.needs_escalation is True
    assert result.escalation_reason is not None


@pytest.mark.asyncio
async def test_escalation_agent_handles_complex_issue(mock_escalation_agent):
    """Test escalation agent handles complex issues."""
    result = await mock_escalation_agent.run(
        issue="Payment failed, need refund",
        customer_history={"previous_issues": 1}
    )
    
    assert result is not None
    assert hasattr(result, 'action_taken')
    assert hasattr(result, 'customer_message')
    assert isinstance(result.requires_human, bool)
