"""
Unit tests for Search Tool
"""

import pytest
from unittest.mock import Mock, patch
from tools.search_tool import SearchTool


class TestSearchTool:
    """Test suite for SearchTool."""
    
    @pytest.mark.asyncio
    async def test_search_documents_success(self, mock_config, mock_credential):
        """Test successful document search."""
        with patch('tools.search_tool.SearchIndexClient'), \
             patch('tools.search_tool.SearchClient') as mock_search_client:
            
            # Setup mock search results
            mock_result = Mock()
            mock_result.get = lambda key, default=None: {
                "filename": "test_invoice.pdf",
                "summary": "Invoice from Acme Corp for $1,234.56",
                "document_type": "invoice",
                "content_type": "application/pdf",
                "upload_date": "2024-01-15T00:00:00Z",
                "@search.score": 0.95
            }.get(key, default)
            
            mock_client = Mock()
            mock_client.search = Mock(return_value=[mock_result])
            mock_search_client.return_value = mock_client
            
            # Create tool and search
            tool = SearchTool(mock_config, mock_credential)
            tool.enabled = True  # Override initialization check
            result = await tool.execute("invoice acme corp", top=5)
            
            # Assertions
            assert result["query"] == "invoice acme corp"
            assert result["count"] == 1
            assert len(result["results"]) == 1
            assert result["results"][0]["filename"] == "test_invoice.pdf"
            assert result["results"][0]["score"] == 0.95
    
    @pytest.mark.asyncio
    async def test_search_disabled(self, mock_config, mock_credential):
        """Test search when search endpoint is not configured."""
        # Set search endpoint to None
        config_no_search = mock_config
        config_no_search.search_endpoint = None
        
        with patch('tools.search_tool.SearchIndexClient'), \
             patch('tools.search_tool.SearchClient'):
            
            tool = SearchTool(config_no_search, mock_credential)
            result = await tool.execute("test query")
            
            # Assertions
            assert result["count"] == 0
            assert "error" in result
            assert result["error"] == "Search not configured"
    
    @pytest.mark.asyncio
    async def test_add_document(self, mock_config, mock_credential):
        """Test adding document to search index."""
        with patch('tools.search_tool.SearchIndexClient'), \
             patch('tools.search_tool.SearchClient') as mock_search_client:
            
            mock_client = Mock()
            mock_client.upload_documents = Mock(return_value=[Mock(succeeded=True)])
            mock_search_client.return_value = mock_client
            
            # Create tool
            tool = SearchTool(mock_config, mock_credential)
            tool.enabled = True
            
            # Add document
            document = {
                "id": "doc-123",
                "filename": "test.pdf",
                "content": "Test content",
                "summary": "Test summary",
                "document_type": "invoice",
                "content_type": "application/pdf",
                "size_bytes": 1024,
                "upload_date": "2024-01-15T00:00:00Z",
                "extracted_entities": ["Acme Corp", "$1,234.56"]
            }
            
            result = await tool.add_document(document)
            
            # Assertions
            assert result == True
            mock_client.upload_documents.assert_called_once()
    
    @pytest.mark.asyncio
    async def test_search_with_filters(self, mock_config, mock_credential):
        """Test search with OData filters."""
        with patch('tools.search_tool.SearchIndexClient'), \
             patch('tools.search_tool.SearchClient') as mock_search_client:
            
            mock_client = Mock()
            mock_client.search = Mock(return_value=[])
            mock_search_client.return_value = mock_client
            
            # Create tool
            tool = SearchTool(mock_config, mock_credential)
            tool.enabled = True
            
            # Search with filter
            await tool.execute(
                "invoice",
                top=10,
                filters="document_type eq 'invoice' and upload_date gt 2024-01-01"
            )
            
            # Verify filter was passed
            call_args = mock_client.search.call_args
            assert call_args.kwargs["filter"] == "document_type eq 'invoice' and upload_date gt 2024-01-01"
    
    @pytest.mark.asyncio
    async def test_search_error_handling(self, mock_config, mock_credential):
        """Test error handling during search."""
        with patch('tools.search_tool.SearchIndexClient'), \
             patch('tools.search_tool.SearchClient') as mock_search_client:
            
            mock_client = Mock()
            mock_client.search = Mock(side_effect=Exception("Search service error"))
            mock_search_client.return_value = mock_client
            
            # Create tool
            tool = SearchTool(mock_config, mock_credential)
            tool.enabled = True
            
            # Search should return error in result
            result = await tool.execute("test query")
            
            assert result["count"] == 0
            assert "error" in result
            assert "Search service error" in result["error"]
