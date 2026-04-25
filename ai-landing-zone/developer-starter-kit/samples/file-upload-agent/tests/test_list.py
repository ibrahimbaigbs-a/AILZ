"""
Unit tests for List Tool
"""

import pytest
from unittest.mock import Mock, patch
from datetime import datetime, timezone
from tools.list_tool import ListTool


class TestListTool:
    """Test suite for ListTool."""
    
    @pytest.mark.asyncio
    async def test_list_all_files(self, mock_config, mock_credential):
        """Test listing all files."""
        with patch('tools.list_tool.BlobServiceClient') as mock_blob_service:
            # Setup mock blob list
            mock_blob1 = Mock()
            mock_blob1.name = "document1.pdf"
            mock_blob1.size = 1024 * 1024  # 1 MB
            mock_blob1.last_modified = datetime(2024, 1, 15, tzinfo=timezone.utc)
            mock_blob1.content_settings = Mock(content_type="application/pdf")
            
            mock_blob2 = Mock()
            mock_blob2.name = "image.jpg"
            mock_blob2.size = 512 * 1024  # 0.5 MB
            mock_blob2.last_modified = datetime(2024, 1, 20, tzinfo=timezone.utc)
            mock_blob2.content_settings = Mock(content_type="image/jpeg")
            
            mock_container = Mock()
            mock_container.list_blobs = Mock(return_value=[mock_blob1, mock_blob2])
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and list files
            tool = ListTool(mock_config, mock_credential)
            result = await tool.execute()
            
            # Assertions
            assert result["total_count"] == 2
            assert result["total_size_mb"] == 1.5
            assert len(result["files"]) == 2
            assert result["files"][0]["filename"] == "document1.pdf"
            assert result["files"][1]["filename"] == "image.jpg"
    
    @pytest.mark.asyncio
    async def test_list_filter_by_file_type(self, mock_config, mock_credential):
        """Test filtering by file type."""
        with patch('tools.list_tool.BlobServiceClient') as mock_blob_service:
            # Setup mock blob list
            mock_blob_pdf = Mock()
            mock_blob_pdf.name = "document.pdf"
            mock_blob_pdf.size = 1024 * 1024
            mock_blob_pdf.last_modified = datetime(2024, 1, 15, tzinfo=timezone.utc)
            mock_blob_pdf.content_settings = Mock(content_type="application/pdf")
            
            mock_blob_jpg = Mock()
            mock_blob_jpg.name = "image.jpg"
            mock_blob_jpg.size = 512 * 1024
            mock_blob_jpg.last_modified = datetime(2024, 1, 20, tzinfo=timezone.utc)
            mock_blob_jpg.content_settings = Mock(content_type="image/jpeg")
            
            mock_container = Mock()
            mock_container.list_blobs = Mock(return_value=[mock_blob_pdf, mock_blob_jpg])
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and list files with filter
            tool = ListTool(mock_config, mock_credential)
            result = await tool.execute(file_type="pdf")
            
            # Assertions
            assert result["total_count"] == 1
            assert result["files"][0]["filename"] == "document.pdf"
    
    @pytest.mark.asyncio
    async def test_list_filter_by_size(self, mock_config, mock_credential):
        """Test filtering by file size."""
        with patch('tools.list_tool.BlobServiceClient') as mock_blob_service:
            # Setup mock blobs with different sizes
            mock_blob_small = Mock()
            mock_blob_small.name = "small.txt"
            mock_blob_small.size = 100 * 1024  # 0.1 MB
            mock_blob_small.last_modified = datetime(2024, 1, 15, tzinfo=timezone.utc)
            mock_blob_small.content_settings = Mock(content_type="text/plain")
            
            mock_blob_large = Mock()
            mock_blob_large.name = "large.pdf"
            mock_blob_large.size = 10 * 1024 * 1024  # 10 MB
            mock_blob_large.last_modified = datetime(2024, 1, 20, tzinfo=timezone.utc)
            mock_blob_large.content_settings = Mock(content_type="application/pdf")
            
            mock_container = Mock()
            mock_container.list_blobs = Mock(return_value=[mock_blob_small, mock_blob_large])
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and list files with size filter
            tool = ListTool(mock_config, mock_credential)
            result = await tool.execute(min_size_mb=1.0, max_size_mb=20.0)
            
            # Assertions
            assert result["total_count"] == 1
            assert result["files"][0]["filename"] == "large.pdf"
    
    @pytest.mark.asyncio
    async def test_list_filter_by_date(self, mock_config, mock_credential):
        """Test filtering by upload date."""
        with patch('tools.list_tool.BlobServiceClient') as mock_blob_service:
            # Setup mock blobs with different dates
            mock_blob_old = Mock()
            mock_blob_old.name = "old_document.pdf"
            mock_blob_old.size = 1024 * 1024
            mock_blob_old.last_modified = datetime(2023, 12, 1, tzinfo=timezone.utc)
            mock_blob_old.content_settings = Mock(content_type="application/pdf")
            
            mock_blob_new = Mock()
            mock_blob_new.name = "new_document.pdf"
            mock_blob_new.size = 1024 * 1024
            mock_blob_new.last_modified = datetime(2024, 1, 15, tzinfo=timezone.utc)
            mock_blob_new.content_settings = Mock(content_type="application/pdf")
            
            mock_container = Mock()
            mock_container.list_blobs = Mock(return_value=[mock_blob_old, mock_blob_new])
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and list files with date filter
            tool = ListTool(mock_config, mock_credential)
            result = await tool.execute(uploaded_after="2024-01-01")
            
            # Assertions
            assert result["total_count"] == 1
            assert result["files"][0]["filename"] == "new_document.pdf"
    
    @pytest.mark.asyncio
    async def test_list_sort_by_name(self, mock_config, mock_credential):
        """Test sorting by filename."""
        with patch('tools.list_tool.BlobServiceClient') as mock_blob_service:
            # Setup mock blobs
            mock_blob_z = Mock()
            mock_blob_z.name = "z_file.txt"
            mock_blob_z.size = 1024
            mock_blob_z.last_modified = datetime(2024, 1, 15, tzinfo=timezone.utc)
            mock_blob_z.content_settings = Mock(content_type="text/plain")
            
            mock_blob_a = Mock()
            mock_blob_a.name = "a_file.txt"
            mock_blob_a.size = 1024
            mock_blob_a.last_modified = datetime(2024, 1, 16, tzinfo=timezone.utc)
            mock_blob_a.content_settings = Mock(content_type="text/plain")
            
            mock_container = Mock()
            mock_container.list_blobs = Mock(return_value=[mock_blob_z, mock_blob_a])
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and list files sorted by name
            tool = ListTool(mock_config, mock_credential)
            result = await tool.execute(sort_by="name")
            
            # Assertions
            assert result["files"][0]["filename"] == "a_file.txt"
            assert result["files"][1]["filename"] == "z_file.txt"
    
    @pytest.mark.asyncio
    async def test_list_sort_by_date(self, mock_config, mock_credential):
        """Test sorting by upload date."""
        with patch('tools.list_tool.BlobServiceClient') as mock_blob_service:
            # Setup mock blobs
            mock_blob_old = Mock()
            mock_blob_old.name = "old.txt"
            mock_blob_old.size = 1024
            mock_blob_old.last_modified = datetime(2024, 1, 10, tzinfo=timezone.utc)
            mock_blob_old.content_settings = Mock(content_type="text/plain")
            
            mock_blob_new = Mock()
            mock_blob_new.name = "new.txt"
            mock_blob_new.size = 1024
            mock_blob_new.last_modified = datetime(2024, 1, 20, tzinfo=timezone.utc)
            mock_blob_new.content_settings = Mock(content_type="text/plain")
            
            mock_container = Mock()
            mock_container.list_blobs = Mock(return_value=[mock_blob_old, mock_blob_new])
            
            mock_service = Mock()
            mock_service.get_container_client = Mock(return_value=mock_container)
            mock_blob_service.return_value = mock_service
            
            # Create tool and list files sorted by date (descending)
            tool = ListTool(mock_config, mock_credential)
            result = await tool.execute(sort_by="date")
            
            # Assertions
            assert result["files"][0]["filename"] == "new.txt"
            assert result["files"][1]["filename"] == "old.txt"
