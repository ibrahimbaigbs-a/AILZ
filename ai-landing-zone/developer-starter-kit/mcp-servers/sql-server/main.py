"""
SQL Server MCP Server
Database queries and schema inspection
"""

from flask import Flask, request, jsonify
from opencensus.ext.azure.log_exporter import AzureLogHandler
import os
import logging
import pyodbc
import pandas as pd
from datetime import datetime
from typing import Optional, Dict, Any, List
from sqlalchemy import create_engine, text, inspect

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

# Default query timeout (seconds)
DEFAULT_QUERY_TIMEOUT = int(os.getenv('DEFAULT_QUERY_TIMEOUT', '30'))

# Maximum rows returned per query
MAX_ROWS = int(os.getenv('MAX_ROWS', '1000'))


def log_mcp_event(event_type: str, details: dict, success: bool = True):
    """Log MCP server events with structured data"""
    properties = {
        'custom_dimensions': {
            'mcp_server': 'sql-server',
            'event_type': event_type,
            'success': success,
            'environment': os.getenv('ENVIRONMENT', 'unknown'),
            **details
        }
    }
    
    if success:
        logger.info(f"SQL Server MCP: {event_type}", extra=properties)
    else:
        logger.error(f"SQL Server MCP: {event_type}", extra=properties)


def get_connection_string() -> str:
    """
    Get SQL Server connection string from environment or Key Vault
    
    Environment variables:
    - SQL_CONNECTION_STRING: Direct connection string
    - SQL_SERVER: Server hostname
    - SQL_DATABASE: Database name
    - SQL_USERNAME: Username
    - SQL_PASSWORD: Password (from Key Vault preferred)
    """
    # Check for direct connection string
    conn_str = os.getenv('SQL_CONNECTION_STRING')
    if conn_str:
        return conn_str
    
    # Build connection string from components
    server = os.getenv('SQL_SERVER')
    database = os.getenv('SQL_DATABASE')
    username = os.getenv('SQL_USERNAME')
    password = os.getenv('SQL_PASSWORD')
    
    if not all([server, database, username, password]):
        raise ValueError('SQL connection parameters not configured. Set SQL_CONNECTION_STRING or SQL_SERVER/DATABASE/USERNAME/PASSWORD')
    
    # Build connection string with ODBC Driver 18 (latest)
    driver = '{ODBC Driver 18 for SQL Server}'
    conn_str = f'DRIVER={driver};SERVER={server};DATABASE={database};UID={username};PWD={password};Encrypt=yes;TrustServerCertificate=no;Connection Timeout=30;'
    
    return conn_str


@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    try:
        # Test database connection
        conn_str = get_connection_string()
        with pyodbc.connect(conn_str, timeout=5) as conn:
            cursor = conn.cursor()
            cursor.execute("SELECT 1")
            cursor.fetchone()
        
        return jsonify({
            'status': 'healthy',
            'server': 'sql-server-mcp',
            'version': '1.0.0',
            'database_connection': 'ok',
            'max_rows': MAX_ROWS,
            'query_timeout': DEFAULT_QUERY_TIMEOUT
        }), 200
    
    except Exception as e:
        logger.error(f"Health check failed: {str(e)}")
        return jsonify({
            'status': 'unhealthy',
            'server': 'sql-server-mcp',
            'version': '1.0.0',
            'database_connection': 'failed',
            'error': str(e)
        }), 503


@app.route('/mcp/tools/list', methods=['GET'])
def list_tools():
    """List available MCP tools"""
    tools = [
        {
            'name': 'execute_query',
            'description': 'Execute a SQL query and return results',
            'parameters': {
                'query': {
                    'type': 'string',
                    'description': 'SQL query to execute (SELECT statements only)',
                    'required': True
                },
                'max_rows': {
                    'type': 'integer',
                    'description': 'Maximum number of rows to return',
                    'required': False,
                    'default': MAX_ROWS
                }
            }
        },
        {
            'name': 'list_tables',
            'description': 'List all tables in the database',
            'parameters': {}
        },
        {
            'name': 'describe_table',
            'description': 'Get schema information for a specific table',
            'parameters': {
                'table_name': {
                    'type': 'string',
                    'description': 'Name of the table to describe',
                    'required': True
                }
            }
        },
        {
            'name': 'get_table_row_count',
            'description': 'Get row count for a specific table',
            'parameters': {
                'table_name': {
                    'type': 'string',
                    'description': 'Name of the table',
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
        if tool_name == 'execute_query':
            result = execute_query(parameters)
        elif tool_name == 'list_tables':
            result = list_tables()
        elif tool_name == 'describe_table':
            result = describe_table(parameters)
        elif tool_name == 'get_table_row_count':
            result = get_table_row_count(parameters)
        else:
            return jsonify({'error': f'Unknown tool: {tool_name}'}), 404
        
        duration_ms = int((datetime.now() - start_time).total_seconds() * 1000)
        
        log_mcp_event('tool_call', {
            'tool_name': tool_name,
            'duration_ms': duration_ms,
            'row_count': result.get('row_count', 0) if isinstance(result, dict) else 0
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


def execute_query(parameters: dict) -> dict:
    """
    Execute a SQL query (SELECT only for safety)
    
    Returns results as list of dictionaries
    """
    query = parameters.get('query')
    max_rows = parameters.get('max_rows', MAX_ROWS)
    
    if not query:
        raise ValueError('query parameter is required')
    
    # Safety check: only allow SELECT queries
    query_lower = query.strip().lower()
    if not query_lower.startswith('select'):
        raise ValueError('Only SELECT queries are allowed for safety. Use Azure Data Studio or SQL Management Studio for DDL/DML operations.')
    
    # Prevent dangerous keywords
    dangerous_keywords = ['drop', 'delete', 'truncate', 'insert', 'update', 'exec', 'execute']
    for keyword in dangerous_keywords:
        if keyword in query_lower:
            raise ValueError(f'Query contains disallowed keyword: {keyword}')
    
    conn_str = get_connection_string()
    
    with pyodbc.connect(conn_str, timeout=DEFAULT_QUERY_TIMEOUT) as conn:
        # Use pandas for easy JSON conversion
        df = pd.read_sql(query, conn)
        
        # Limit rows
        if len(df) > max_rows:
            df = df.head(max_rows)
            truncated = True
        else:
            truncated = False
        
        # Convert to list of dictionaries
        results = df.to_dict('records')
        
        return {
            'success': True,
            'row_count': len(results),
            'column_count': len(df.columns),
            'columns': list(df.columns),
            'rows': results,
            'truncated': truncated,
            'max_rows': max_rows
        }


def list_tables() -> dict:
    """
    List all tables in the database
    """
    conn_str = get_connection_string()
    engine = create_engine(f'mssql+pyodbc:///?odbc_connect={conn_str}')
    
    inspector = inspect(engine)
    tables = inspector.get_table_names()
    
    return {
        'success': True,
        'tables': tables,
        'count': len(tables)
    }


def describe_table(parameters: dict) -> dict:
    """
    Get schema information for a table
    """
    table_name = parameters.get('table_name')
    
    if not table_name:
        raise ValueError('table_name parameter is required')
    
    conn_str = get_connection_string()
    engine = create_engine(f'mssql+pyodbc:///?odbc_connect={conn_str}')
    
    inspector = inspect(engine)
    
    # Check if table exists
    tables = inspector.get_table_names()
    if table_name not in tables:
        raise ValueError(f'Table "{table_name}" does not exist')
    
    # Get columns
    columns = inspector.get_columns(table_name)
    
    # Get primary keys
    pk = inspector.get_pk_constraint(table_name)
    primary_keys = pk.get('constrained_columns', []) if pk else []
    
    # Get foreign keys
    foreign_keys = inspector.get_foreign_keys(table_name)
    
    # Get indexes
    indexes = inspector.get_indexes(table_name)
    
    # Format columns
    column_info = []
    for col in columns:
        column_info.append({
            'name': col['name'],
            'type': str(col['type']),
            'nullable': col['nullable'],
            'default': str(col['default']) if col.get('default') else None,
            'primary_key': col['name'] in primary_keys
        })
    
    return {
        'success': True,
        'table_name': table_name,
        'columns': column_info,
        'column_count': len(column_info),
        'primary_keys': primary_keys,
        'foreign_keys': foreign_keys,
        'indexes': indexes
    }


def get_table_row_count(parameters: dict) -> dict:
    """
    Get row count for a table
    """
    table_name = parameters.get('table_name')
    
    if not table_name:
        raise ValueError('table_name parameter is required')
    
    # Sanitize table name to prevent SQL injection
    if not table_name.replace('_', '').replace('.', '').isalnum():
        raise ValueError('Invalid table name format')
    
    conn_str = get_connection_string()
    
    with pyodbc.connect(conn_str, timeout=DEFAULT_QUERY_TIMEOUT) as conn:
        cursor = conn.cursor()
        cursor.execute(f"SELECT COUNT(*) FROM {table_name}")
        row_count = cursor.fetchone()[0]
    
    return {
        'success': True,
        'table_name': table_name,
        'row_count': row_count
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
    
    logger.info(f"Starting SQL Server MCP Server on {host}:{port}")
    logger.info(f"Query timeout: {DEFAULT_QUERY_TIMEOUT} seconds")
    logger.info(f"Max rows per query: {MAX_ROWS}")
    
    # Run Flask app
    app.run(host=host, port=port, debug=False)
