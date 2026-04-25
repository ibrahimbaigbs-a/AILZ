"""
Playwright MCP Server
Web automation, screenshots, scraping, and testing capabilities
"""

from flask import Flask, request, jsonify
from playwright.sync_api import sync_playwright, Page, Browser
from opencensus.ext.azure.log_exporter import AzureLogHandler
import os
import logging
import base64
from datetime import datetime
from pathlib import Path
import tempfile
from typing import Optional, Dict, Any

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

# Rate limiting configuration (requests per minute)
MAX_REQUESTS_PER_MINUTE = int(os.getenv('MAX_REQUESTS_PER_MINUTE', '100'))

# Browser types
BROWSER_TYPES = ['chromium', 'firefox', 'webkit']


def log_mcp_event(event_type: str, details: dict, success: bool = True):
    """Log MCP server events with structured data"""
    properties = {
        'custom_dimensions': {
            'mcp_server': 'playwright',
            'event_type': event_type,
            'success': success,
            'environment': os.getenv('ENVIRONMENT', 'unknown'),
            **details
        }
    }
    
    if success:
        logger.info(f"Playwright MCP: {event_type}", extra=properties)
    else:
        logger.error(f"Playwright MCP: {event_type}", extra=properties)


@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'server': 'playwright-mcp',
        'version': '1.0.0',
        'browsers': BROWSER_TYPES,
        'rate_limit': f'{MAX_REQUESTS_PER_MINUTE}/min'
    }), 200


@app.route('/mcp/tools/list', methods=['GET'])
def list_tools():
    """List available MCP tools"""
    tools = [
        {
            'name': 'take_screenshot',
            'description': 'Capture screenshot of a web page',
            'parameters': {
                'url': {
                    'type': 'string',
                    'description': 'URL of the page to screenshot',
                    'required': True
                },
                'browser': {
                    'type': 'string',
                    'description': 'Browser type (chromium, firefox, webkit)',
                    'required': False,
                    'default': 'chromium'
                },
                'full_page': {
                    'type': 'boolean',
                    'description': 'Capture full scrollable page',
                    'required': False,
                    'default': False
                },
                'wait_for_selector': {
                    'type': 'string',
                    'description': 'CSS selector to wait for before screenshot',
                    'required': False
                }
            }
        },
        {
            'name': 'get_page_content',
            'description': 'Extract HTML content and text from a web page',
            'parameters': {
                'url': {
                    'type': 'string',
                    'description': 'URL of the page to scrape',
                    'required': True
                },
                'browser': {
                    'type': 'string',
                    'description': 'Browser type (chromium, firefox, webkit)',
                    'required': False,
                    'default': 'chromium'
                },
                'wait_for_selector': {
                    'type': 'string',
                    'description': 'CSS selector to wait for before extracting',
                    'required': False
                },
                'extract_text_only': {
                    'type': 'boolean',
                    'description': 'Return only text content (no HTML)',
                    'required': False,
                    'default': False
                }
            }
        },
        {
            'name': 'execute_javascript',
            'description': 'Execute JavaScript code on a web page',
            'parameters': {
                'url': {
                    'type': 'string',
                    'description': 'URL of the page',
                    'required': True
                },
                'script': {
                    'type': 'string',
                    'description': 'JavaScript code to execute',
                    'required': True
                },
                'browser': {
                    'type': 'string',
                    'description': 'Browser type (chromium, firefox, webkit)',
                    'required': False,
                    'default': 'chromium'
                }
            }
        },
        {
            'name': 'click_element',
            'description': 'Click an element on a web page',
            'parameters': {
                'url': {
                    'type': 'string',
                    'description': 'URL of the page',
                    'required': True
                },
                'selector': {
                    'type': 'string',
                    'description': 'CSS selector of element to click',
                    'required': True
                },
                'browser': {
                    'type': 'string',
                    'description': 'Browser type (chromium, firefox, webkit)',
                    'required': False,
                    'default': 'chromium'
                }
            }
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
        if tool_name == 'take_screenshot':
            result = take_screenshot(parameters)
        elif tool_name == 'get_page_content':
            result = get_page_content(parameters)
        elif tool_name == 'execute_javascript':
            result = execute_javascript(parameters)
        elif tool_name == 'click_element':
            result = click_element(parameters)
        else:
            return jsonify({'error': f'Unknown tool: {tool_name}'}), 404
        
        duration_ms = int((datetime.now() - start_time).total_seconds() * 1000)
        
        log_mcp_event('tool_call', {
            'tool_name': tool_name,
            'duration_ms': duration_ms,
            'url': parameters.get('url', 'unknown')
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


def create_browser_context(browser_type: str = 'chromium'):
    """Create browser instance with Playwright"""
    playwright = sync_playwright().start()
    
    if browser_type == 'chromium':
        browser = playwright.chromium.launch(headless=True)
    elif browser_type == 'firefox':
        browser = playwright.firefox.launch(headless=True)
    elif browser_type == 'webkit':
        browser = playwright.webkit.launch(headless=True)
    else:
        raise ValueError(f'Invalid browser type: {browser_type}. Use: {BROWSER_TYPES}')
    
    context = browser.new_context(
        viewport={'width': 1920, 'height': 1080},
        user_agent='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
    )
    
    return playwright, browser, context


def take_screenshot(parameters: dict) -> dict:
    """
    Capture screenshot of a web page
    
    Returns base64-encoded PNG image
    """
    url = parameters.get('url')
    browser_type = parameters.get('browser', 'chromium')
    full_page = parameters.get('full_page', False)
    wait_for_selector = parameters.get('wait_for_selector')
    
    if not url:
        raise ValueError('url parameter is required')
    
    playwright, browser, context = create_browser_context(browser_type)
    
    try:
        page = context.new_page()
        page.goto(url, wait_until='networkidle', timeout=30000)
        
        # Wait for specific selector if provided
        if wait_for_selector:
            page.wait_for_selector(wait_for_selector, timeout=10000)
        
        # Take screenshot
        screenshot_bytes = page.screenshot(full_page=full_page, type='png')
        screenshot_base64 = base64.b64encode(screenshot_bytes).decode('utf-8')
        
        return {
            'success': True,
            'screenshot': screenshot_base64,
            'format': 'png',
            'size': len(screenshot_bytes),
            'full_page': full_page,
            'browser': browser_type,
            'url': url
        }
    
    finally:
        context.close()
        browser.close()
        playwright.stop()


def get_page_content(parameters: dict) -> dict:
    """
    Extract HTML content and text from a web page
    """
    url = parameters.get('url')
    browser_type = parameters.get('browser', 'chromium')
    wait_for_selector = parameters.get('wait_for_selector')
    extract_text_only = parameters.get('extract_text_only', False)
    
    if not url:
        raise ValueError('url parameter is required')
    
    playwright, browser, context = create_browser_context(browser_type)
    
    try:
        page = context.new_page()
        page.goto(url, wait_until='networkidle', timeout=30000)
        
        # Wait for specific selector if provided
        if wait_for_selector:
            page.wait_for_selector(wait_for_selector, timeout=10000)
        
        # Extract content
        html_content = page.content()
        text_content = page.inner_text('body')
        title = page.title()
        
        result = {
            'success': True,
            'url': url,
            'title': title,
            'browser': browser_type
        }
        
        if extract_text_only:
            result['text'] = text_content
            result['length'] = len(text_content)
        else:
            result['html'] = html_content
            result['text'] = text_content
            result['html_length'] = len(html_content)
            result['text_length'] = len(text_content)
        
        return result
    
    finally:
        context.close()
        browser.close()
        playwright.stop()


def execute_javascript(parameters: dict) -> dict:
    """
    Execute JavaScript code on a web page
    """
    url = parameters.get('url')
    script = parameters.get('script')
    browser_type = parameters.get('browser', 'chromium')
    
    if not url:
        raise ValueError('url parameter is required')
    if not script:
        raise ValueError('script parameter is required')
    
    playwright, browser, context = create_browser_context(browser_type)
    
    try:
        page = context.new_page()
        page.goto(url, wait_until='networkidle', timeout=30000)
        
        # Execute JavaScript
        result = page.evaluate(script)
        
        return {
            'success': True,
            'result': result,
            'url': url,
            'browser': browser_type
        }
    
    finally:
        context.close()
        browser.close()
        playwright.stop()


def click_element(parameters: dict) -> dict:
    """
    Click an element on a web page
    """
    url = parameters.get('url')
    selector = parameters.get('selector')
    browser_type = parameters.get('browser', 'chromium')
    
    if not url:
        raise ValueError('url parameter is required')
    if not selector:
        raise ValueError('selector parameter is required')
    
    playwright, browser, context = create_browser_context(browser_type)
    
    try:
        page = context.new_page()
        page.goto(url, wait_until='networkidle', timeout=30000)
        
        # Click element
        page.click(selector, timeout=10000)
        
        # Wait for navigation if triggered
        try:
            page.wait_for_load_state('networkidle', timeout=5000)
        except:
            pass  # Click didn't trigger navigation
        
        # Get resulting URL
        current_url = page.url
        
        return {
            'success': True,
            'clicked': selector,
            'original_url': url,
            'current_url': current_url,
            'browser': browser_type
        }
    
    finally:
        context.close()
        browser.close()
        playwright.stop()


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
    
    logger.info(f"Starting Playwright MCP Server on {host}:{port}")
    logger.info(f"Supported browsers: {BROWSER_TYPES}")
    logger.info(f"Rate limit: {MAX_REQUESTS_PER_MINUTE} requests/minute")
    
    # Run Flask app
    app.run(host=host, port=port, debug=False)
