"""
Unit tests for Upload Tool
"""

import pytest
from unittest.mock import Mock, patch, AsyncMock
from tools.upload_tool import UploadTool


class TestUploadTool:
    """Test suite for UploadTool."""
    
    @pytest.mark.asyncio
    async def test_upload_file_success(self, mock_config, mock_credential, sample_file_path):
        """Test successful file upload."""
        with patch('tools.upload_tool.BlobServiceClient') as mock_blob_service:
            # Setup mocks
            mock_container = Mock()
            mock_blob = Mock()
            mock_blob.upload_blob = AsyncMock()
            mock_blob.get_blob_properties = Mock(
                return_value=Mock(last_modified="2024-01-01T00:00:00Z")
            )
            mock_blob.url = "https://test-storage.blob.core.windows.net/test-documents/test_document.txt"
            
            mock_container.exists = Mock(return_value=True)
            mock_container.get_blob_client = Mock(return_value=mock_blob)
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and upload file
            tool = UploadTool(mock_config, mock_credential)
            result = await tool.execute(sample_file_path)
            
            # Assertions
            assert result["filename"] == "test_document.txt"
            assert result["size_bytes"] > 0
            assert result["content_type"] == "text/plain"
            assert "url" in result
            mock_blob.upload_blob.assert_called_once()
    
    @pytest.mark.asyncio
    async def test_upload_file_validation_file_type(self, mock_config, mock_credential, tmp_path):
        """Test file type validation."""
        # Create disallowed file type
        invalid_file = tmp_path / "test.exe"
        invalid_file.write_bytes(b"test content")
        
        with patch('tools.upload_tool.BlobServiceClient'):
            tool = UploadTool(mock_config, mock_credential)
            
            with pytest.raises(ValueError, match="File type not allowed"):
                await tool.execute(str(invalid_file))
    
    @pytest.mark.asyncio
    async def test_upload_file_validation_file_size(self, mock_config, mock_credential, tmp_path):
        """Test file size validation."""
        # Create oversized file
        large_file = tmp_path / "large.pdf"
        large_file.write_bytes(b"x" * (mock_config.max_file_size_mb * 1024 * 1024 + 1))
        
        with patch('tools.upload_tool.BlobServiceClient'):
            tool = UploadTool(mock_config, mock_credential)
            
            with pytest.raises(ValueError, match="File size .* exceeds maximum"):
                await tool.execute(str(large_file))
    
    @pytest.mark.asyncio
    async def test_upload_file_not_found(self, mock_config, mock_credential):
        """Test upload with non-existent file."""
        with patch('tools.upload_tool.BlobServiceClient'):
            tool = UploadTool(mock_config, mock_credential)
            
            with pytest.raises(FileNotFoundError):
                await tool.execute("/nonexistent/file.txt")
    
    @pytest.mark.asyncio
    async def test_upload_retry_logic(self, mock_config, mock_credential, sample_file_path):
        """Test retry logic on upload failure."""
        with patch('tools.upload_tool.BlobServiceClient') as mock_blob_service:
            # Setup mocks to fail twice, then succeed
            mock_container = Mock()
            mock_blob = Mock()
            mock_blob.upload_blob = AsyncMock(
                side_effect=[Exception("Network error"), Exception("Network error"), Mock()]
            )
            mock_blob.get_blob_properties = Mock(
                return_value=Mock(last_modified="2024-01-01T00:00:00Z")
            )
            mock_blob.url = "https://test-storage.blob.core.windows.net/test-documents/test_document.txt"
            
            mock_container.exists = Mock(return_value=True)
            mock_container.get_blob_client = Mock(return_value=mock_blob)
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and upload file
            with patch('asyncio.sleep', new_callable=AsyncMock):  # Mock sleep to speed up test
                tool = UploadTool(mock_config, mock_credential)
                result = await tool.execute(sample_file_path)
            
            # Assertions
            assert result["filename"] == "test_document.txt"
            assert mock_blob.upload_blob.call_count == 3  # 2 failures + 1 success
    
    def test_detect_content_type(self, mock_config, mock_credential):
        """Test content type detection."""
        with patch('tools.upload_tool.BlobServiceClient'):
            tool = UploadTool(mock_config, mock_credential)
            
            assert tool._detect_content_type("document.pdf") == "application/pdf"
            assert tool._detect_content_type("image.jpg") == "image/jpeg"
            assert tool._detect_content_type("data.json") == "application/json"
            assert tool._detect_content_type("file.unknown") == "application/octet-stream"
