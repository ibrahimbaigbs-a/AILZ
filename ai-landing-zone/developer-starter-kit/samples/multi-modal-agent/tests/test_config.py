"""Test configuration module"""

import pytest
from config import AgentConfig


def test_config_from_env(monkeypatch):
    """Test loading configuration from environment variables."""
    monkeypatch.setenv('AZURE_AI_FOUNDRY_ENDPOINT', 'https://test.api.azureml.ms')
    monkeypatch.setenv('AZURE_AI_FOUNDRY_DEPLOYMENT', 'gpt-5.1')
    monkeypatch.setenv('MAX_IMAGE_SIZE_MB', '25')
    monkeypatch.setenv('VISION_MODEL_TEMPERATURE', '0.5')
    
    config = AgentConfig.from_env()
    
    assert config.ai_foundry_endpoint == 'https://test.api.azureml.ms'
    assert config.ai_foundry_deployment == 'gpt-5.1'
    assert config.max_image_size_mb == 25
    assert config.vision_model_temperature == 0.5


def test_config_validation_missing_endpoint():
    """Test configuration validation for missing endpoint."""
    with pytest.raises(ValueError, match="AZURE_AI_FOUNDRY_ENDPOINT is required"):
        AgentConfig(ai_foundry_endpoint="")


def test_config_temperature_validation():
    """Test temperature range validation."""
    with pytest.raises(ValueError, match="temperature must be between"):
        AgentConfig(
            ai_foundry_endpoint="https://test.api.azureml.ms",
            vision_model_temperature=1.5  # Invalid
        )


def test_config_max_tokens_validation():
    """Test max tokens validation."""
    with pytest.raises(ValueError, match="max_tokens must be at least"):
        AgentConfig(
            ai_foundry_endpoint="https://test.api.azureml.ms",
            vision_model_max_tokens=50  # Too low
        )


def test_is_image_format_allowed(config):
    """Test image format validation."""
    assert config.is_image_format_allowed("test.png")
    assert config.is_image_format_allowed("test.jpg")
    assert config.is_image_format_allowed("test.jpeg")
    assert not config.is_image_format_allowed("test.pdf")
    assert not config.is_image_format_allowed("test.docx")


def test_is_image_size_valid(config):
    """Test image size validation."""
    # 10 MB (valid)
    assert config.is_image_size_valid(10 * 1024 * 1024)
    
    # 20 MB (valid - at limit)
    assert config.is_image_size_valid(20 * 1024 * 1024)
    
    # 25 MB (invalid - exceeds limit)
    assert not config.is_image_size_valid(25 * 1024 * 1024)
