"""
Terraform MCP Server
Infrastructure as Code operations and state inspection
"""

from flask import Flask, request, jsonify
from opencensus.ext.azure.log_exporter import AzureLogHandler
import os
import logging
import subprocess
import json
import tempfile
import shutil
from datetime import datetime
from pathlib import Path
from typing import Optional, Dict, Any, List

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

# Terraform workspace directory
WORKSPACE_DIR = Path('/tmp/terraform-workspaces')

# Terraform operation timeout (seconds)
TERRAFORM_TIMEOUT = int(os.getenv('TERRAFORM_TIMEOUT', '300'))


def log_mcp_event(event_type: str, details: dict, success: bool = True):
    """Log MCP server events with structured data"""
    properties = {
        'custom_dimensions': {
            'mcp_server': 'terraform',
            'event_type': event_type,
            'success': success,
            'environment': os.getenv('ENVIRONMENT', 'unknown'),
            **details
        }
    }
    
    if success:
        logger.info(f"Terraform MCP: {event_type}", extra=properties)
    else:
        logger.error(f"Terraform MCP: {event_type}", extra=properties)


def run_terraform_command(cmd: List[str], cwd: Path, timeout: int = TERRAFORM_TIMEOUT) -> Dict[str, Any]:
    """
    Run a Terraform command and return output
    
    Returns:
        dict with 'success', 'stdout', 'stderr', 'exit_code'
    """
    try:
        result = subprocess.run(
            cmd,
            cwd=str(cwd),
            capture_output=True,
            text=True,
            timeout=timeout,
            env={**os.environ, 'TF_IN_AUTOMATION': '1', 'TF_CLI_ARGS': '-no-color'}
        )
        
        return {
            'success': result.returncode == 0,
            'stdout': result.stdout,
            'stderr': result.stderr,
            'exit_code': result.returncode
        }
    
    except subprocess.TimeoutExpired as e:
        return {
            'success': False,
            'stdout': '',
            'stderr': f'Command timed out after {timeout} seconds',
            'exit_code': -1
        }
    
    except Exception as e:
        return {
            'success': False,
            'stdout': '',
            'stderr': str(e),
            'exit_code': -1
        }


@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    try:
        # Test Terraform installation
        result = subprocess.run(
            ['terraform', 'version'],
            capture_output=True,
            text=True,
            timeout=5
        )
        
        version = result.stdout.split('\n')[0] if result.returncode == 0 else 'unknown'
        
        return jsonify({
            'status': 'healthy',
            'server': 'terraform-mcp',
            'version': '1.0.0',
            'terraform_version': version,
            'timeout': TERRAFORM_TIMEOUT
        }), 200
    
    except Exception as e:
        logger.error(f"Health check failed: {str(e)}")
        return jsonify({
            'status': 'unhealthy',
            'server': 'terraform-mcp',
            'version': '1.0.0',
            'error': str(e)
        }), 503


@app.route('/mcp/tools/list', methods=['GET'])
def list_tools():
    """List available MCP tools"""
    tools = [
        {
            'name': 'terraform_validate',
            'description': 'Validate Terraform configuration files',
            'parameters': {
                'config_content': {
                    'type': 'string',
                    'description': 'Terraform configuration (.tf file content)',
                    'required': True
                }
            }
        },
        {
            'name': 'terraform_plan',
            'description': 'Generate and show Terraform execution plan',
            'parameters': {
                'config_content': {
                    'type': 'string',
                    'description': 'Terraform configuration (.tf file content)',
                    'required': True
                },
                'var_file_content': {
                    'type': 'string',
                    'description': 'Terraform variables file (.tfvars content)',
                    'required': False
                }
            }
        },
        {
            'name': 'terraform_show_state',
            'description': 'Show current Terraform state (requires state file)',
            'parameters': {
                'state_content': {
                    'type': 'string',
                    'description': 'Terraform state file JSON content',
                    'required': True
                }
            }
        },
        {
            'name': 'terraform_format',
            'description': 'Format Terraform configuration to canonical style',
            'parameters': {
                'config_content': {
                    'type': 'string',
                    'description': 'Terraform configuration to format',
                    'required': True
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
        if tool_name == 'terraform_validate':
            result = terraform_validate(parameters)
        elif tool_name == 'terraform_plan':
            result = terraform_plan(parameters)
        elif tool_name == 'terraform_show_state':
            result = terraform_show_state(parameters)
        elif tool_name == 'terraform_format':
            result = terraform_format(parameters)
        else:
            return jsonify({'error': f'Unknown tool: {tool_name}'}), 404
        
        duration_ms = int((datetime.now() - start_time).total_seconds() * 1000)
        
        log_mcp_event('tool_call', {
            'tool_name': tool_name,
            'duration_ms': duration_ms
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


def terraform_validate(parameters: dict) -> dict:
    """
    Validate Terraform configuration
    """
    config_content = parameters.get('config_content')
    
    if not config_content:
        raise ValueError('config_content parameter is required')
    
    # Create temporary workspace
    with tempfile.TemporaryDirectory(dir=WORKSPACE_DIR) as workspace:
        workspace_path = Path(workspace)
        
        # Write configuration file
        config_file = workspace_path / 'main.tf'
        config_file.write_text(config_content)
        
        # Run terraform init
        init_result = run_terraform_command(['terraform', 'init'], workspace_path, timeout=60)
        
        if not init_result['success']:
            return {
                'success': False,
                'valid': False,
                'error': 'Terraform init failed',
                'details': init_result['stderr']
            }
        
        # Run terraform validate
        validate_result = run_terraform_command(['terraform', 'validate', '-json'], workspace_path)
        
        if validate_result['success']:
            try:
                validation_output = json.loads(validate_result['stdout'])
                
                return {
                    'success': True,
                    'valid': validation_output.get('valid', False),
                    'diagnostics': validation_output.get('diagnostics', []),
                    'error_count': validation_output.get('error_count', 0),
                    'warning_count': validation_output.get('warning_count', 0)
                }
            except json.JSONDecodeError:
                return {
                    'success': True,
                    'valid': True,
                    'diagnostics': [],
                    'error_count': 0,
                    'warning_count': 0
                }
        else:
            return {
                'success': False,
                'valid': False,
                'error': validate_result['stderr']
            }


def terraform_plan(parameters: dict) -> dict:
    """
    Generate Terraform execution plan
    """
    config_content = parameters.get('config_content')
    var_file_content = parameters.get('var_file_content')
    
    if not config_content:
        raise ValueError('config_content parameter is required')
    
    # Create temporary workspace
    with tempfile.TemporaryDirectory(dir=WORKSPACE_DIR) as workspace:
        workspace_path = Path(workspace)
        
        # Write configuration file
        config_file = workspace_path / 'main.tf'
        config_file.write_text(config_content)
        
        # Write variables file if provided
        if var_file_content:
            var_file = workspace_path / 'terraform.tfvars'
            var_file.write_text(var_file_content)
        
        # Run terraform init
        init_result = run_terraform_command(['terraform', 'init'], workspace_path, timeout=60)
        
        if not init_result['success']:
            return {
                'success': False,
                'error': 'Terraform init failed',
                'details': init_result['stderr']
            }
        
        # Run terraform plan
        plan_cmd = ['terraform', 'plan', '-out=tfplan']
        plan_result = run_terraform_command(plan_cmd, workspace_path)
        
        if plan_result['success']:
            # Run terraform show to get plan details
            show_result = run_terraform_command(['terraform', 'show', '-json', 'tfplan'], workspace_path)
            
            if show_result['success']:
                try:
                    plan_json = json.loads(show_result['stdout'])
                    
                    return {
                        'success': True,
                        'plan_output': plan_result['stdout'],
                        'plan_json': plan_json,
                        'resource_changes': plan_json.get('resource_changes', [])
                    }
                except json.JSONDecodeError:
                    return {
                        'success': True,
                        'plan_output': plan_result['stdout'],
                        'plan_json': None
                    }
            else:
                return {
                    'success': True,
                    'plan_output': plan_result['stdout'],
                    'plan_json': None
                }
        else:
            return {
                'success': False,
                'error': 'Terraform plan failed',
                'details': plan_result['stderr']
            }


def terraform_show_state(parameters: dict) -> dict:
    """
    Show Terraform state
    """
    state_content = parameters.get('state_content')
    
    if not state_content:
        raise ValueError('state_content parameter is required')
    
    # Create temporary workspace
    with tempfile.TemporaryDirectory(dir=WORKSPACE_DIR) as workspace:
        workspace_path = Path(workspace)
        
        # Write state file
        state_file = workspace_path / 'terraform.tfstate'
        state_file.write_text(state_content)
        
        # Run terraform show
        show_result = run_terraform_command(['terraform', 'show', '-json', 'terraform.tfstate'], workspace_path)
        
        if show_result['success']:
            try:
                state_json = json.loads(show_result['stdout'])
                
                resources = state_json.get('values', {}).get('root_module', {}).get('resources', [])
                
                return {
                    'success': True,
                    'state_json': state_json,
                    'resources': resources,
                    'resource_count': len(resources)
                }
            except json.JSONDecodeError:
                return {
                    'success': False,
                    'error': 'Invalid state file format'
                }
        else:
            return {
                'success': False,
                'error': 'Failed to read state',
                'details': show_result['stderr']
            }


def terraform_format(parameters: dict) -> dict:
    """
    Format Terraform configuration
    """
    config_content = parameters.get('config_content')
    
    if not config_content:
        raise ValueError('config_content parameter is required')
    
    # Create temporary workspace
    with tempfile.TemporaryDirectory(dir=WORKSPACE_DIR) as workspace:
        workspace_path = Path(workspace)
        
        # Write configuration file
        config_file = workspace_path / 'main.tf'
        config_file.write_text(config_content)
        
        # Run terraform fmt
        fmt_result = run_terraform_command(['terraform', 'fmt', 'main.tf'], workspace_path)
        
        if fmt_result['success'] or fmt_result['exit_code'] == 0:
            # Read formatted content
            formatted_content = config_file.read_text()
            
            return {
                'success': True,
                'formatted_content': formatted_content,
                'changed': formatted_content != config_content
            }
        else:
            return {
                'success': False,
                'error': 'Terraform fmt failed',
                'details': fmt_result['stderr']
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
    
    logger.info(f"Starting Terraform MCP Server on {host}:{port}")
    logger.info(f"Terraform operation timeout: {TERRAFORM_TIMEOUT} seconds")
    
    # Ensure workspace directory exists
    WORKSPACE_DIR.mkdir(parents=True, exist_ok=True)
    
    # Run Flask app
    app.run(host=host, port=port, debug=False)
