"""
Unit tests for Multi-Modal Agent tools
"""

import pytest
import asyncio
from pathlib import Path
from unittest.mock import Mock, AsyncMock, patch, MagicMock

# Import configuration
import sys
sys.path.insert(0, str(Path(__file__).parent.parent))

from config import AgentConfig


@pytest.fixture
def config():
    """Create test configuration."""
    return AgentConfig(
        ai_foundry_endpoint="https://test.westus.api.azureml.ms",
        ai_foundry_deployment="gpt-4o",
        max_image_size_mb=20,
        vision_model_temperature=0.3,
        vision_model_max_tokens=4000,
        enable_security_review=True,
        security_frameworks=["CAF", "WAF", "CIS"],
        ocr_min_confidence=0.7,
        detect_anomalies=True,
        anomaly_threshold=2.0
    )


@pytest.fixture
def mock_credential():
    """Create mock Azure credential."""
    return Mock()


@pytest.fixture
def mock_ai_client():
    """Create mock AI Project Client."""
    client = Mock()
    
    # Mock inference
    client.inference = Mock()
    client.inference.get_chat_completions = AsyncMock()
    
    # Mock completion response
    mock_completion = Mock()
    mock_choice = Mock()
    mock_message = Mock()
    mock_message.content = '{"result": "test"}'
    mock_choice.message = mock_message
    mock_completion.choices = [mock_choice]
    
    client.inference.get_chat_completions.return_value = mock_completion
    
    return client


@pytest.fixture
def sample_image_path(tmp_path):
    """Create a temporary test image."""
    image_path = tmp_path / "test_image.png"
    
    # Create a simple 100x100 PNG image
    from PIL import Image
    img = Image.new('RGB', (100, 100), color='red')
    img.save(image_path)
    
    return str(image_path)


@pytest.fixture
def sample_large_image_path(tmp_path):
    """Create a temporary large test image (exceeds max size)."""
    image_path = tmp_path / "large_image.png"
    
    # Create a large image (> 20 MB)
    from PIL import Image
    img = Image.new('RGB', (5000, 5000), color='blue')
    img.save(image_path)
    
    return str(image_path)
