"""
Test configuration and fixtures for File Upload Agent tests
"""

import pytest
import os
from unittest.mock import Mock, AsyncMock
from config import AgentConfig


@pytest.fixture
def mock_config():
    """Fixture providing mock AgentConfig."""
    return AgentConfig(
        storage_account_url="https://test-storage.blob.core.windows.net",
        storage_container_name="test-documents",
        ai_foundry_endpoint="https://test-foundry.api.azureml.ms",
        ai_foundry_deployment="gpt-5.1",
        search_endpoint="https://test-search.search.windows.net",
        search_index_name="test-index",
        max_file_size_mb=50,
        allowed_file_types=['pdf', 'docx', 'txt', 'jpg', 'png']
    )


@pytest.fixture
def mock_credential():
    """Fixture providing mock Azure credential."""
    credential = Mock()
    credential.get_token = Mock(return_value=Mock(token="mock-token"))
    return credential


@pytest.fixture
def sample_file_path(tmp_path):
    """Fixture providing a temporary test file."""
    test_file = tmp_path / "test_document.txt"
    test_file.write_text("This is a test document for the File Upload Agent.")
    return str(test_file)


@pytest.fixture
def sample_pdf_path(tmp_path):
    """Fixture providing a temporary PDF file."""
    test_pdf = tmp_path / "test_invoice.pdf"
    # Create a minimal PDF (not a real PDF, just for size testing)
    test_pdf.write_bytes(b"%PDF-1.4\nTest PDF content")
    return str(test_pdf)


@pytest.fixture
def sample_image_path(tmp_path):
    """Fixture providing a temporary image file."""
    test_image = tmp_path / "test_diagram.png"
    # Create a minimal PNG (not a real image, just for testing)
    test_image.write_bytes(b"\x89PNG\r\n\x1a\n" + b"\x00" * 100)
    return str(test_image)


@pytest.fixture
def mock_blob_service_client():
    """Fixture providing mock BlobServiceClient."""
    mock_client = Mock()
    mock_container = Mock()
    mock_blob = Mock()
    
    # Configure container client
    mock_container.exists = Mock(return_value=True)
    mock_container.get_blob_client = Mock(return_value=mock_blob)
    mock_container.list_blobs = Mock(return_value=[])
    
    # Configure blob client
    mock_blob.exists = Mock(return_value=True)
    mock_blob.upload_blob = AsyncMock()
    mock_blob.download_blob = Mock()
    mock_blob.get_blob_properties = Mock()
    
    # Configure service client
    mock_client.get_container_client = Mock(return_value=mock_container)
    
    return mock_client


@pytest.fixture
def mock_ai_client():
    """Fixture providing mock AI Project Client."""
    mock_client = Mock()
    mock_inference = Mock()
    mock_chat = Mock()
    mock_completions = Mock()
    
    # Configure completion response
    mock_response = Mock()
    mock_response.choices = [
        Mock(message=Mock(content="Analysis result: Test document analyzed successfully."))
    ]
    
    mock_completions.create = AsyncMock(return_value=mock_response)
    mock_chat.completions = mock_completions
    mock_inference.chat = mock_chat
    mock_client.inference = mock_inference
    
    return mock_client


@pytest.fixture
def mock_search_client():
    """Fixture providing mock SearchClient."""
    mock_client = Mock()
    mock_client.upload_documents = AsyncMock(return_value=[Mock(succeeded=True)])
    mock_client.search = Mock(return_value=[])
    return mock_client


@pytest.fixture
def mock_search_index_client():
    """Fixture providing mock SearchIndexClient."""
    mock_client = Mock()
    mock_client.list_indexes = Mock(return_value=[])
    mock_client.create_index = Mock()
    return mock_client
