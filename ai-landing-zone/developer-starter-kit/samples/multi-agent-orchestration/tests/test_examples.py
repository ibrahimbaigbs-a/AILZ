"""
End-to-end tests for example scripts.
"""

import pytest
from examples.sequential_example import run_sequential_example
from examples.concurrent_example import run_concurrent_example
from examples.group_chat_example import run_group_chat_example
from examples.handoff_example import run_handoff_example


@pytest.mark.asyncio
async def test_sequential_example_completes():
    """Test sequential example runs end-to-end."""
    result = await run_sequential_example()
    
    assert result is not None
    assert result.final_output is not None
    assert len(result.execution_order) == 3
    assert result.total_execution_time > 0


@pytest.mark.asyncio
async def test_concurrent_example_completes():
    """Test concurrent example runs end-to-end."""
    result = await run_concurrent_example()
    
    assert result is not None
    assert len(result.combined_output) == 5  # 5 languages
    assert result.time_saved >= 0
    assert result.total_execution_time > 0


@pytest.mark.asyncio
async def test_group_chat_example_completes():
    """Test group chat example runs end-to-end."""
    result = await run_group_chat_example()
    
    assert result is not None
    assert len(result.conversation_history) > 0
    assert result.final_decision is not None
    assert result.total_rounds > 0


@pytest.mark.asyncio
async def test_handoff_example_completes():
    """Test handoff example runs end-to-end."""
    result = await run_handoff_example()
    
    assert result is not None
    assert result.agent_name is not None
    assert result.response is not None
    assert result.classification in ["basic_query", "needs_escalation"]
