"""Test image analysis tool"""

import pytest
from pathlib import Path
from tools.image_analysis_tool import ImageAnalysisTool


@pytest.mark.asyncio
async def test_image_analysis_success(config, mock_credential, mock_ai_client, sample_image_path):
    """Test successful image analysis."""
    # Mock response
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "description": "A red square image",
        "objects": [{"name": "square", "confidence": 0.95}],
        "tags": ["red", "geometry", "simple"],
        "scene": "indoor",
        "quality": "high"
    }
    '''
    
    tool = ImageAnalysisTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path)
    
    assert result["description"] == "A red square image"
    assert len(result["objects"]) == 1
    assert result["objects"][0]["name"] == "square"
    assert result["scene"] == "indoor"
    assert "red" in result["tags"]


@pytest.mark.asyncio
async def test_image_analysis_file_not_found(config, mock_credential, mock_ai_client):
    """Test image analysis with non-existent file."""
    tool = ImageAnalysisTool(config, mock_credential, mock_ai_client)
    
    with pytest.raises(FileNotFoundError):
        await tool.execute("nonexistent_image.png")


@pytest.mark.asyncio
async def test_image_analysis_invalid_format(config, mock_credential, mock_ai_client, tmp_path):
    """Test image analysis with unsupported format."""
    # Create a PDF file
    pdf_path = tmp_path / "test.pdf"
    pdf_path.write_text("fake pdf")
    
    tool = ImageAnalysisTool(config, mock_credential, mock_ai_client)
    
    with pytest.raises(ValueError, match="Unsupported image format"):
        await tool.execute(str(pdf_path))


@pytest.mark.asyncio
async def test_image_analysis_image_too_large(config, mock_credential, mock_ai_client, sample_large_image_path):
    """Test image analysis with image exceeding size limit."""
    tool = ImageAnalysisTool(config, mock_credential, mock_ai_client)
    
    with pytest.raises(ValueError, match="Image too large"):
        await tool.execute(sample_large_image_path)


@pytest.mark.asyncio
async def test_image_analysis_api_error(config, mock_credential, mock_ai_client, sample_image_path):
    """Test image analysis with API error."""
    # Mock API error
    mock_ai_client.inference.get_chat_completions.side_effect = Exception("API error")
    
    tool = ImageAnalysisTool(config, mock_credential, mock_ai_client)
    
    with pytest.raises(RuntimeError, match="Failed to analyze image"):
        await tool.execute(sample_image_path)
