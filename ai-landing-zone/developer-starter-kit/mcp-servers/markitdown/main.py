"""
MarkItDown MCP Server
Converts documents (PDF, DOCX, PPTX, HTML) to Markdown format
"""

from flask import Flask, request, jsonify
from markitdown import MarkItDown
from opencensus.ext.azure.log_exporter import AzureLogHandler
import os
import logging
import tempfile
import base64
from datetime import datetime
from pathlib import Path

# Initialize Flask app
app = Flask(__name__)

# Configure logging
logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

# Add Application Insights handler if configured
app_insights_conn = os.getenv('APPLICATIONINSIGHTS_CONNECTION_STRING')
if app_insights_conn:
    logger.addHandler(AzureLogHandler(connection_string=app_insights_conn))
    logger.info("Application Insights logging enabled")

# Initialize MarkItDown converter
md_converter = MarkItDown()

# Supported file extensions
SUPPORTED_FORMATS = {
    '.pdf': 'PDF',
    '.docx': 'Microsoft Word',
    '.doc': 'Microsoft Word (legacy)',
    '.pptx': 'PowerPoint',
    '.ppt': 'PowerPoint (legacy)',
    '.html': 'HTML',
    '.htm': 'HTML',
    '.xlsx': 'Excel',
    '.xls': 'Excel (legacy)'
}


def log_mcp_event(event_type: str, details: dict, success: bool = True):
    """Log MCP server events with structured data"""
    properties = {
        'custom_dimensions': {
            'mcp_server': 'markitdown',
            'event_type': event_type,
            'success': success,
            'environment': os.getenv('ENVIRONMENT', 'unknown'),
            **details
        }
    }
    
    if success:
        logger.info(f"MarkItDown MCP: {event_type}", extra=properties)
    else:
        logger.error(f"MarkItDown MCP: {event_type}", extra=properties)


@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'server': 'markitdown-mcp',
        'version': '1.0.0',
        'supported_formats': list(SUPPORTED_FORMATS.keys())
    }), 200


@app.route('/mcp/tools/list', methods=['GET'])
def list_tools():
    """List available MCP tools"""
    tools = [
        {
            'name': 'convert_to_markdown',
            'description': 'Convert documents (PDF, DOCX, PPTX, HTML, Excel) to Markdown format',
            'parameters': {
                'file_url': {
                    'type': 'string',
                    'description': 'URL of the document to convert',
                    'required': False
                },
                'file_base64': {
                    'type': 'string',
                    'description': 'Base64-encoded document content',
                    'required': False
                },
                'file_extension': {
                    'type': 'string',
                    'description': 'File extension (.pdf, .docx, etc.)',
                    'required': True
                }
            }
        },
        {
            'name': 'list_supported_formats',
            'description': 'List all supported document formats for conversion',
            'parameters': {}
        }
    ]
    
    log_mcp_event('list_tools', {'tool_count': len(tools)})
    
    return jsonify({
        'tools': tools,
        'count': len(tools)
    }), 200


@app.route('/mcp/tools/call', methods=['POST'])
def call_tool():
    """Execute an MCP tool"""
    start_time = datetime.now()
    
    try:
        data = request.get_json()
        tool_name = data.get('tool')
        parameters = data.get('parameters', {})
        
        if not tool_name:
            return jsonify({'error': 'Tool name is required'}), 400
        
        # Route to appropriate tool handler
        if tool_name == 'convert_to_markdown':
            result = convert_to_markdown(parameters)
        elif tool_name == 'list_supported_formats':
            result = list_supported_formats()
        else:
            return jsonify({'error': f'Unknown tool: {tool_name}'}), 404
        
        duration_ms = int((datetime.now() - start_time).total_seconds() * 1000)
        
        log_mcp_event('tool_call', {
            'tool_name': tool_name,
            'duration_ms': duration_ms,
            'result_size': len(str(result))
        })
        
        return jsonify(result), 200
    
    except Exception as e:
        duration_ms = int((datetime.now() - start_time).total_seconds() * 1000)
        
        log_mcp_event('tool_call', {
            'tool_name': tool_name if 'tool_name' in locals() else 'unknown',
            'duration_ms': duration_ms,
            'error': str(e)
        }, success=False)
        
        return jsonify({
            'error': str(e),
            'type': type(e).__name__
        }), 500


def convert_to_markdown(parameters: dict) -> dict:
    """
    Convert document to Markdown format
    
    Supports:
    - file_url: Download from URL
    - file_base64: Process base64-encoded content
    - file_extension: Required to determine file type
    """
    file_url = parameters.get('file_url')
    file_base64 = parameters.get('file_base64')
    file_extension = parameters.get('file_extension', '').lower()
    
    if not file_extension:
        raise ValueError('file_extension parameter is required')
    
    if file_extension not in SUPPORTED_FORMATS:
        raise ValueError(f'Unsupported format: {file_extension}. Supported: {list(SUPPORTED_FORMATS.keys())}')
    
    if not file_url and not file_base64:
        raise ValueError('Either file_url or file_base64 parameter is required')
    
    # Create temporary file for processing
    with tempfile.NamedTemporaryFile(suffix=file_extension, delete=False) as temp_file:
        temp_path = Path(temp_file.name)
        
        try:
            # Download or decode file content
            if file_url:
                import requests
                response = requests.get(file_url, timeout=30)
                response.raise_for_status()
                temp_file.write(response.content)
                logger.info(f"Downloaded file from URL: {file_url}")
            elif file_base64:
                file_content = base64.b64decode(file_base64)
                temp_file.write(file_content)
                logger.info(f"Decoded base64 content ({len(file_content)} bytes)")
            
            temp_file.flush()
            
            # Convert to Markdown
            logger.info(f"Converting {file_extension} to Markdown")
            result = md_converter.convert(str(temp_path))
            
            markdown_content = result.text_content if hasattr(result, 'text_content') else str(result)
            
            return {
                'success': True,
                'markdown': markdown_content,
                'format': SUPPORTED_FORMATS[file_extension],
                'length': len(markdown_content),
                'file_extension': file_extension
            }
        
        finally:
            # Clean up temporary file
            if temp_path.exists():
                temp_path.unlink()


def list_supported_formats() -> dict:
    """List all supported document formats"""
    formats = [
        {
            'extension': ext,
            'description': desc
        }
        for ext, desc in SUPPORTED_FORMATS.items()
    ]
    
    return {
        'success': True,
        'formats': formats,
        'count': len(formats)
    }


@app.errorhandler(404)
def not_found(error):
    """Handle 404 errors"""
    return jsonify({'error': 'Endpoint not found'}), 404


@app.errorhandler(500)
def internal_error(error):
    """Handle 500 errors"""
    logger.error(f"Internal server error: {str(error)}")
    return jsonify({'error': 'Internal server error'}), 500


if __name__ == '__main__':
    # Get configuration from environment
    host = os.getenv('MCP_HOST', '0.0.0.0')
    port = int(os.getenv('MCP_PORT', 8080))
    
    logger.info(f"Starting MarkItDown MCP Server on {host}:{port}")
    logger.info(f"Supported formats: {list(SUPPORTED_FORMATS.keys())}")
    
    # Run Flask app
    app.run(host=host, port=port, debug=False)
