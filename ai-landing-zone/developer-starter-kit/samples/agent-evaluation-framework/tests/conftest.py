"""
Pytest configuration and shared fixtures for agent evaluation tests.
"""

import pytest
from pathlib import Path
from typing import Dict, List, Any
from config import EvaluationConfig


@pytest.fixture
def temp_config(tmp_path: Path) -> EvaluationConfig:
    """Create temporary evaluation configuration for testing.
    
    Args:
        tmp_path: Pytest temporary directory
        
    Returns:
        EvaluationConfig instance with temp directories
    """
    return EvaluationConfig(
        ai_foundry_endpoint="https://test.westus.api.azureml.ms",
        ai_foundry_deployment="gpt-test",
        app_insights_connection_string=None,
        enable_groundedness_metric=True,
        enable_relevance_metric=True,
        cost_per_1m_input_tokens=5.00,
        cost_per_1m_output_tokens=15.00,
        latency_threshold_seconds=3.0,
        parallel_workers=2,
        results_dir=tmp_path / "results",
        datasets_dir=tmp_path / "datasets"
    )


@pytest.fixture
def sample_dataset() -> Dict:
    """Create sample test dataset.
    
    Returns:
        Sample dataset dictionary
    """
    return {
        "name": "test-dataset",
        "version": "1.0",
        "created": "2025-12-01",
        "author": "Test Suite",
        "description": "Sample dataset for testing",
        "queries": [
            {
                "id": "q1",
                "query": "What is the capital of France?",
                "expected": "Paris",
                "category": "geography",
                "difficulty": "easy"
            },
            {
                "id": "q2",
                "query": "What is 2+2?",
                "expected": "4",
                "category": "math",
                "difficulty": "easy"
            },
            {
                "id": "q3",
                "query": "What is the meaning of life?",
                "expected": "42",
                "category": "philosophy",
                "difficulty": "hard"
            }
        ]
    }


@pytest.fixture
def sample_agent_results() -> List[Dict]:
    """Create sample agent results for testing.
    
    Returns:
        List of agent result dictionaries
    """
    return [
        {
            "query_id": "q1",
            "query": "What is the capital of France?",
            "expected": "Paris",
            "response": "Paris",
            "latency": 1.2,
            "tokens": {"input": 10, "output": 5},
            "category": "geography"
        },
        {
            "query_id": "q2",
            "query": "What is 2+2?",
            "expected": "4",
            "response": "4",
            "latency": 0.8,
            "tokens": {"input": 8, "output": 3},
            "category": "math"
        },
        {
            "query_id": "q3",
            "query": "What is the meaning of life?",
            "expected": "42",
            "response": "The answer to the ultimate question is 42",
            "latency": 2.1,
            "tokens": {"input": 12, "output": 15},
            "category": "philosophy"
        }
    ]


@pytest.fixture
def mock_agent():
    """Create mock agent for testing.
    
    Returns:
        Mock agent class with .run() method
    """
    class MockAgent:
        """Mock agent for testing evaluator."""
        
        version = "1.0"
        
        def __init__(self, responses: Dict[str, str]):
            """Initialize mock agent with predefined responses.
            
            Args:
                responses: Dictionary mapping queries to responses
            """
            self.responses = responses
        
        def run(self, query: str) -> str:
            """Run agent on query.
            
            Args:
                query: User query
                
            Returns:
                Predefined response for this query
            """
            return self.responses.get(query, "I don't know")
    
    return MockAgent


@pytest.fixture
def mock_agent_with_correct_answers(mock_agent):
    """Create mock agent that answers all questions correctly.
    
    Args:
        mock_agent: Mock agent class fixture
        
    Returns:
        Mock agent instance with correct answers
    """
    return mock_agent({
        "What is the capital of France?": "Paris",
        "What is 2+2?": "4",
        "What is the meaning of life?": "42"
    })


@pytest.fixture
def mock_agent_with_mixed_answers(mock_agent):
    """Create mock agent with mixed correct/incorrect answers.
    
    Args:
        mock_agent: Mock agent class fixture
        
    Returns:
        Mock agent instance with mixed answers
    """
    return mock_agent({
        "What is the capital of France?": "Paris",  # Correct
        "What is 2+2?": "5",  # Incorrect
        "What is the meaning of life?": "I don't know"  # Incorrect
    })
