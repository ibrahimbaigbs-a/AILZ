"""
Unit tests for Analyze Tool
"""

import pytest
from unittest.mock import Mock, patch, AsyncMock
from tools.analyze_tool import AnalyzeTool


class TestAnalyzeTool:
    """Test suite for AnalyzeTool."""
    
    @pytest.mark.asyncio
    async def test_analyze_text_document(self, mock_config, mock_credential, sample_file_path):
        """Test analysis of text document."""
        with patch('tools.analyze_tool.AIProjectClient') as mock_ai_project:
            # Setup mock AI response
            mock_client = Mock()
            mock_inference = Mock()
            mock_chat = Mock()
            mock_completions = Mock()
            
            mock_response = Mock()
            mock_response.choices = [
                Mock(message=Mock(
                    content="Document Type: Technical Documentation\nSummary: This is a test document for the File Upload Agent."
                ))
            ]
            
            mock_completions.create = AsyncMock(return_value=mock_response)
            mock_chat.completions = mock_completions
            mock_inference.chat = mock_chat
            mock_client.inference = mock_inference
            mock_ai_project.return_value = mock_client
            
            # Create tool and analyze document
            tool = AnalyzeTool(mock_config, mock_credential)
            result = await tool.execute(sample_file_path, analysis_type="general")
            
            # Assertions
            assert result["document_type"] == "general"
            assert "summary" in result
            assert "full_analysis" in result
            assert mock_completions.create.called
    
    @pytest.mark.asyncio
    async def test_analyze_image_document(self, mock_config, mock_credential, sample_image_path):
        """Test analysis of image file."""
        with patch('tools.analyze_tool.AIProjectClient') as mock_ai_project:
            # Setup mock AI response
            mock_client = Mock()
            mock_inference = Mock()
            mock_chat = Mock()
            mock_completions = Mock()
            
            mock_response = Mock()
            mock_response.choices = [
                Mock(message=Mock(
                    content="Image Type: Architecture Diagram\nComponents: Web Server, Database, Load Balancer"
                ))
            ]
            
            mock_completions.create = AsyncMock(return_value=mock_response)
            mock_chat.completions = mock_completions
            mock_inference.chat = mock_chat
            mock_client.inference = mock_inference
            mock_ai_project.return_value = mock_client
            
            # Create tool and analyze image
            tool = AnalyzeTool(mock_config, mock_credential)
            result = await tool.execute(sample_image_path, analysis_type="diagram")
            
            # Assertions
            assert result["document_type"] == "diagram"
            assert "full_analysis" in result
            
            # Verify image was base64 encoded in request
            call_args = mock_completions.create.call_args
            messages = call_args.kwargs["messages"]
            assert len(messages) > 0
            assert any("image_url" in str(content) for content in messages[0]["content"])
    
    @pytest.mark.asyncio
    async def test_analyze_invoice(self, mock_config, mock_credential, sample_pdf_path):
        """Test invoice analysis."""
        with patch('tools.analyze_tool.AIProjectClient') as mock_ai_project:
            mock_client = Mock()
            mock_inference = Mock()
            mock_chat = Mock()
            mock_completions = Mock()
            
            mock_response = Mock()
            mock_response.choices = [
                Mock(message=Mock(
                    content="""Vendor: Acme Corp
                    Invoice Number: INV-12345
                    Date: 2024-01-15
                    Total: $1,234.56
                    Payment Terms: Net 30"""
                ))
            ]
            
            mock_completions.create = AsyncMock(return_value=mock_response)
            mock_chat.completions = mock_completions
            mock_inference.chat = mock_chat
            mock_client.inference = mock_inference
            mock_ai_project.return_value = mock_client
            
            # Create tool and analyze invoice
            tool = AnalyzeTool(mock_config, mock_credential)
            result = await tool.execute(sample_pdf_path, analysis_type="invoice")
            
            # Assertions
            assert result["document_type"] == "invoice"
            assert "Acme Corp" in result["full_analysis"]
    
    def test_is_image_file(self, mock_config, mock_credential):
        """Test image file detection."""
        with patch('tools.analyze_tool.AIProjectClient'):
            tool = AnalyzeTool(mock_config, mock_credential)
            
            assert tool._is_image_file("photo.jpg") == True
            assert tool._is_image_file("diagram.png") == True
            assert tool._is_image_file("document.pdf") == False
            assert tool._is_image_file("data.txt") == False
    
    def test_build_analysis_prompt(self, mock_config, mock_credential):
        """Test analysis prompt generation."""
        with patch('tools.analyze_tool.AIProjectClient'):
            tool = AnalyzeTool(mock_config, mock_credential)
            
            # Test different analysis types
            general_prompt = tool._build_analysis_prompt("general")
            assert "Document type" in general_prompt
            
            invoice_prompt = tool._build_analysis_prompt("invoice")
            assert "invoice" in invoice_prompt.lower()
            assert "vendor" in invoice_prompt.lower()
            
            diagram_prompt = tool._build_analysis_prompt("diagram")
            assert "diagram" in diagram_prompt.lower()
            assert "components" in diagram_prompt.lower()
            
            # Test custom prompt
            custom = tool._build_analysis_prompt("general", custom_prompt="Custom analysis")
            assert custom == "Custom analysis"
    
    @pytest.mark.asyncio
    async def test_analyze_error_handling(self, mock_config, mock_credential, sample_file_path):
        """Test error handling during analysis."""
        with patch('tools.analyze_tool.AIProjectClient') as mock_ai_project:
            # Setup mock to raise exception
            mock_client = Mock()
            mock_inference = Mock()
            mock_chat = Mock()
            mock_completions = Mock()
            mock_completions.create = AsyncMock(side_effect=Exception("API error"))
            
            mock_chat.completions = mock_completions
            mock_inference.chat = mock_chat
            mock_client.inference = mock_inference
            mock_ai_project.return_value = mock_client
            
            # Create tool and analyze document
            tool = AnalyzeTool(mock_config, mock_credential)
            
            with pytest.raises(Exception, match="API error"):
                await tool.execute(sample_file_path)
