"""
Unit tests for orchestrator implementations.
"""

import pytest
from orchestrators.sequential_orchestrator import SequentialOrchestrator
from orchestrators.concurrent_orchestrator import ConcurrentOrchestrator
from orchestrators.group_chat_orchestrator import GroupChatOrchestrator
from orchestrators.handoff_orchestrator import HandoffOrchestrator


@pytest.mark.asyncio
async def test_sequential_orchestrator_executes_in_order(
    mock_research_agent,
    mock_writing_agent,
    mock_editor_agent
):
    """Test sequential orchestrator executes agents in correct order."""
    orchestrator = SequentialOrchestrator(
        agents=[mock_research_agent, mock_writing_agent, mock_editor_agent]
    )
    
    result = await orchestrator.run(input_data={"topic": "Test"})
    
    assert result is not None
    assert len(result.execution_order) == 3
    assert result.execution_order[0] == "test_researcher"
    assert result.execution_order[1] == "test_writer"
    assert result.execution_order[2] == "test_editor"


@pytest.mark.asyncio
async def test_concurrent_orchestrator_runs_parallel(mock_translator_agent):
    """Test concurrent orchestrator runs agents in parallel."""
    translators = [
        mock_translator_agent,
        mock_translator_agent,
        mock_translator_agent
    ]
    
    orchestrator = ConcurrentOrchestrator(agents=translators)
    
    result = await orchestrator.run(input_data={"text": "Test"})
    
    assert result is not None
    assert len(result.agent_results) == 3
    assert result.time_saved >= 0  # Should save time vs sequential


@pytest.mark.asyncio
async def test_group_chat_orchestrator_conversation():
    """Test group chat orchestrator manages conversation."""
    
    class MockAgent:
        def __init__(self, name):
            self.name = name
    
    agents = [MockAgent("agent1"), MockAgent("agent2"), MockAgent("agent3")]
    
    orchestrator = GroupChatOrchestrator(agents=agents, max_rounds=5)
    
    result = await orchestrator.run(input_data={"task": "Test discussion"})
    
    assert result is not None
    assert len(result.conversation_history) > 0
    assert result.total_rounds <= 5
    assert len(result.participants) == 3


@pytest.mark.asyncio
async def test_handoff_orchestrator_routes_correctly(
    mock_support_agent,
    mock_escalation_agent
):
    """Test handoff orchestrator routes to correct agent."""
    agents = {
        "basic_query": mock_support_agent,
        "needs_escalation": mock_escalation_agent
    }
    
    orchestrator = HandoffOrchestrator(agents=agents)
    
    # Test escalation routing
    result = await orchestrator.run(
        input_data={"query": "I need a refund"}
    )
    
    assert result is not None
    assert result.classification == "needs_escalation"
    assert result.agent_name == "test_escalation"


@pytest.mark.asyncio
async def test_sequential_orchestrator_handles_errors(mock_research_agent):
    """Test sequential orchestrator handles agent errors gracefully."""
    
    class FailingAgent:
        def __init__(self, name):
            self.name = name
        
        async def run(self, *args, **kwargs):
            raise ValueError("Test error")
    
    orchestrator = SequentialOrchestrator(
        agents=[mock_research_agent, FailingAgent("failing_agent")],
        stop_on_error=False  # Continue despite errors
    )
    
    result = await orchestrator.run(input_data={"topic": "Test"})
    
    assert result is not None
    assert len(result.agent_results) == 2
    # First agent should succeed, second should have error
    assert "error" in result.agent_results[1] or result.agent_results[1].get("error")
