"""Test OCR tool"""

import pytest
from tools.ocr_tool import OCRTool


@pytest.mark.asyncio
async def test_ocr_text_extraction_success(config, mock_credential, mock_ai_client, sample_image_path):
    """Test successful text extraction with OCR."""
    # Mock OCR response
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "text": "Invoice\\n\\nInvoice Number: INV-2024-001234\\nDate: November 15, 2024\\nTotal: $20,258.40",
        "confidence": 0.95,
        "language": "en",
        "structured_data": {
            "invoice_number": "INV-2024-001234",
            "date": "November 15, 2024",
            "total": 20258.40,
            "vendor": "Acme Corporation",
            "customer": "Contoso Ltd"
        }
    }
    '''
    
    tool = OCRTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, extract_structured_data=True)
    
    assert "Invoice" in result["text"]
    assert result["confidence"] >= config.ocr_min_confidence
    assert result["language"] == "en"
    assert result["structured_data"] is not None
    assert result["structured_data"]["invoice_number"] == "INV-2024-001234"
    assert result["structured_data"]["total"] == 20258.40


@pytest.mark.asyncio
async def test_ocr_low_confidence_warning(config, mock_credential, mock_ai_client, sample_image_path):
    """Test OCR with low confidence warning."""
    # Mock low confidence response
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "text": "Blurry text",
        "confidence": 0.5,
        "language": "en"
    }
    '''
    
    tool = OCRTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, extract_structured_data=False)
    
    assert result["confidence"] < config.ocr_min_confidence
    assert result["text"] == "Blurry text"


@pytest.mark.asyncio
async def test_ocr_structured_data_extraction(config, mock_credential, mock_ai_client, sample_image_path):
    """Test structured data extraction from invoice."""
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = '''
    {
        "text": "Contract Agreement\\n\\nParties: Acme Corp and Contoso Ltd\\nEffective Date: January 15, 2024",
        "confidence": 0.92,
        "language": "en",
        "structured_data": {
            "document_type": "contract",
            "parties": ["Acme Corporation", "Contoso Ltd"],
            "effective_date": "2024-01-15",
            "term_months": 12
        }
    }
    '''
    
    tool = OCRTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, extract_structured_data=True)
    
    assert result["structured_data"]["document_type"] == "contract"
    assert len(result["structured_data"]["parties"]) == 2
    assert result["structured_data"]["term_months"] == 12


@pytest.mark.asyncio
async def test_ocr_fallback_to_text_only(config, mock_credential, mock_ai_client, sample_image_path):
    """Test OCR fallback when JSON parsing fails."""
    # Mock plain text response (not JSON)
    mock_ai_client.inference.get_chat_completions.return_value.choices[0].message.content = "Plain text without JSON structure"
    
    tool = OCRTool(config, mock_credential, mock_ai_client)
    result = await tool.execute(sample_image_path, extract_structured_data=True)
    
    assert result["text"] == "Plain text without JSON structure"
    assert result["confidence"] == 0.90  # Fallback confidence
