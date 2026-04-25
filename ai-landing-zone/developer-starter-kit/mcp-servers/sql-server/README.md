# SQL Server MCP Server

**Version:** 1.0.0  
**Purpose:** Database queries and schema inspection  
**Port:** 8080

---

## Overview

The SQL Server MCP Server provides database query and schema inspection capabilities for AI agents, enabling them to interact with SQL Server databases for data analysis, reporting, and schema exploration. This is useful for:

- Data analysis and business intelligence queries
- Database schema discovery and documentation
- Table structure inspection and metadata retrieval
- Row counting and data profiling
- Read-only database access for AI agents

---

## Security Model

### Read-Only Access

**This server only allows SELECT queries for safety:**

- ❌ No INSERT, UPDATE, DELETE, or TRUNCATE
- ❌ No DROP TABLE or ALTER TABLE
- ❌ No EXEC or stored procedure execution
- ✅ Only SELECT statements are permitted

**Purpose:** Prevent accidental or malicious database modifications by AI agents.

### Connection Security

- Encrypted connections (TLS/SSL) enforced
- SQL Server authentication via username/password from Azure Key Vault
- Connection strings stored securely (never logged)
- Query parameterization to prevent SQL injection

---

## Available Tools

### 1. `execute_query`

Execute a SELECT query and return results.

**Parameters:**

- `query` (string, required): SQL SELECT query to execute
- `max_rows` (integer, optional): Maximum rows to return (default: 1000)

**Example Request:**

```json
{
  "tool": "execute_query",
  "parameters": {
    "query": "SELECT TOP 10 * FROM Customers WHERE Country = 'USA'",
    "max_rows": 10
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "row_count": 10,
  "column_count": 5,
  "columns": ["CustomerID", "Name", "Email", "Country", "Created"],
  "rows": [
    {"CustomerID": 1, "Name": "John Doe", "Email": "john@example.com", "Country": "USA", "Created": "2024-01-15"},
    ...
  ],
  "truncated": false,
  "max_rows": 1000
}
```

### 2. `list_tables`

List all tables in the database.

**Parameters:** None

**Example Request:**

```json
{
  "tool": "list_tables",
  "parameters": {}
}
```

**Example Response:**

```json
{
  "success": true,
  "tables": ["Customers", "Orders", "Products", "OrderDetails"],
  "count": 4
}
```

### 3. `describe_table`

Get schema information (columns, types, keys) for a specific table.

**Parameters:**

- `table_name` (string, required): Name of the table to describe

**Example Request:**

```json
{
  "tool": "describe_table",
  "parameters": {
    "table_name": "Customers"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "table_name": "Customers",
  "columns": [
    {
      "name": "CustomerID",
      "type": "INTEGER",
      "nullable": false,
      "default": null,
      "primary_key": true
    },
    {
      "name": "Name",
      "type": "VARCHAR(100)",
      "nullable": false,
      "default": null,
      "primary_key": false
    }
  ],
  "column_count": 5,
  "primary_keys": ["CustomerID"],
  "foreign_keys": [],
  "indexes": [
    { "name": "idx_country", "unique": false, "column_names": ["Country"] }
  ]
}
```

### 4. `get_table_row_count`

Get the total number of rows in a table.

**Parameters:**

- `table_name` (string, required): Name of the table

**Example Request:**

```json
{
  "tool": "get_table_row_count",
  "parameters": {
    "table_name": "Orders"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "table_name": "Orders",
  "row_count": 15234
}
```

---

## Endpoints

### Health Check

```
GET /health
```

**Response:**

```json
{
  "status": "healthy",
  "server": "sql-server-mcp",
  "version": "1.0.0",
  "database_connection": "ok",
  "max_rows": 1000,
  "query_timeout": 30
}
```

### List Tools

```
GET /mcp/tools/list
```

Returns all available tools with parameter specifications.

### Call Tool

```
POST /mcp/tools/call
```

Execute a specific tool with parameters.

---

## Environment Variables

| Variable                                | Description               | Required | Default      |
| --------------------------------------- | ------------------------- | -------- | ------------ |
| `MCP_SERVER_NAME`                       | Server identifier         | No       | `sql-server` |
| `MCP_HOST`                              | Bind address              | No       | `0.0.0.0`    |
| `MCP_PORT`                              | Port number               | No       | `8080`       |
| `ENVIRONMENT`                           | Deployment environment    | No       | `dev`        |
| `DEFAULT_QUERY_TIMEOUT`                 | Query timeout (seconds)   | No       | `30`         |
| `MAX_ROWS`                              | Max rows per query        | No       | `1000`       |
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | Application Insights      | No       | None         |
| `SQL_CONNECTION_STRING`                 | Direct connection string  | Yes\*    | None         |
| `SQL_SERVER`                            | Server hostname           | Yes\*    | None         |
| `SQL_DATABASE`                          | Database name             | Yes\*    | None         |
| `SQL_USERNAME`                          | Username                  | Yes\*    | None         |
| `SQL_PASSWORD`                          | Password (from Key Vault) | Yes\*    | None         |

**Note:** Either `SQL_CONNECTION_STRING` OR all of (`SQL_SERVER`, `SQL_DATABASE`, `SQL_USERNAME`, `SQL_PASSWORD`) must be provided.

---

## Connection String Configuration

### Option 1: Direct Connection String (Recommended)

```bash
SQL_CONNECTION_STRING="DRIVER={ODBC Driver 18 for SQL Server};SERVER=myserver.database.windows.net;DATABASE=mydb;UID=myuser;PWD=mypass;Encrypt=yes;TrustServerCertificate=no;Connection Timeout=30;"
```

### Option 2: Component-Based

```bash
SQL_SERVER="myserver.database.windows.net"
SQL_DATABASE="mydb"
SQL_USERNAME="myuser"
SQL_PASSWORD="$(az keyvault secret show --vault-name mykv --name sql-password --query value -o tsv)"
```

### Azure SQL Database Example

```bash
SQL_CONNECTION_STRING="DRIVER={ODBC Driver 18 for SQL Server};SERVER=tcp:myserver.database.windows.net,1433;DATABASE=mydb;UID=myuser;PWD=mypass;Encrypt=yes;TrustServerCertificate=no;Connection Timeout=30;"
```

---

## Local Development

### Build Docker Image

```bash
docker build -t mcp-sql-server:latest .
```

### Run Locally

```bash
docker run -p 8080:8080 \
  -e MCP_SERVER_NAME=sql-server \
  -e ENVIRONMENT=dev \
  -e SQL_SERVER="myserver.database.windows.net" \
  -e SQL_DATABASE="mydb" \
  -e SQL_USERNAME="myuser" \
  -e SQL_PASSWORD="mypassword" \
  mcp-sql-server:latest
```

### Test Health Endpoint

```bash
curl http://localhost:8080/health
```

### Test Query Tool

```bash
curl -X POST http://localhost:8080/mcp/tools/call \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "execute_query",
    "parameters": {
      "query": "SELECT TOP 5 * FROM sys.tables"
    }
  }'
```

---

## Usage Examples

### Example 1: Query Customer Data

**Agent Prompt:**

```
Show me the top 10 customers from the USA
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="sql-server",
    tool="execute_query",
    parameters={
        "query": "SELECT TOP 10 CustomerID, Name, Email FROM Customers WHERE Country = 'USA' ORDER BY Created DESC",
        "max_rows": 10
    }
)

customers = result['rows']
# Returns: [{"CustomerID": 1, "Name": "John Doe", "Email": "john@example.com"}, ...]
```

### Example 2: Discover Database Schema

**Agent Prompt:**

```
What tables are available in the database?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="sql-server",
    tool="list_tables",
    parameters={}
)

tables = result['tables']
# Returns: ["Customers", "Orders", "Products", ...]
```

### Example 3: Inspect Table Structure

**Agent Prompt:**

```
What columns does the Orders table have?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="sql-server",
    tool="describe_table",
    parameters={
        "table_name": "Orders"
    }
)

columns = result['columns']
# Returns: [{"name": "OrderID", "type": "INTEGER", "nullable": false, ...}, ...]
```

### Example 4: Count Table Rows

**Agent Prompt:**

```
How many orders are in the database?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="sql-server",
    tool="get_table_row_count",
    parameters={
        "table_name": "Orders"
    }
)

row_count = result['row_count']
# Returns: 15234
```

---

## Monitoring & Logging

### Application Insights Integration

All tool calls are logged to Application Insights with:

- Query text (sanitized, no sensitive data)
- Execution duration
- Row count returned
- Success/failure status

**Example Query (KQL):**

```kusto
traces
| where customDimensions.mcp_server == "sql-server"
| where customDimensions.event_type == "tool_call"
| summarize
    TotalQueries = count(),
    AvgDuration = avg(toreal(customDimensions.duration_ms)),
    AvgRowCount = avg(toreal(customDimensions.row_count))
    by tostring(customDimensions.tool_name)
```

---

## Error Handling

### Common Errors

**1. Disallowed Query Type**

```json
{
  "error": "Only SELECT queries are allowed for safety. Use Azure Data Studio or SQL Management Studio for DDL/DML operations."
}
```

**Solution:** Use SELECT statements only. Perform DDL/DML operations via SQL Management Studio.

**2. Table Not Found**

```json
{
  "error": "Table \"MissingTable\" does not exist"
}
```

**Solution:** Use `list_tables` to discover available tables first.

**3. Query Timeout**

```json
{
  "error": "Query timeout exceeded (30 seconds)"
}
```

**Solution:** Optimize query with indexes or increase `DEFAULT_QUERY_TIMEOUT`.

**4. Connection Failed**

```json
{
  "error": "Login failed for user 'myuser'"
}
```

**Solution:** Verify SQL credentials in Key Vault and Azure SQL firewall rules.

---

## Security Considerations

### Query Restrictions

- Only SELECT queries allowed
- Dangerous keywords blocked (DROP, DELETE, INSERT, UPDATE, EXEC)
- Query timeout enforced (default 30 seconds)
- Row limit enforced (default 1000 rows)

### Connection Security

- Encrypted connections mandatory (TLS/SSL)
- Passwords stored in Azure Key Vault
- No connection strings logged
- Managed identity authentication recommended for Azure SQL

### SQL Injection Prevention

- Parameterized queries via pandas `read_sql()`
- Table name sanitization (alphanumeric + underscore + dot only)
- No dynamic SQL construction from user input

---

## Performance

### Typical Operation Times

- Simple query (< 100 rows): ~200-500ms
- Complex query (1000 rows): ~1-3 seconds
- List tables: ~100-200ms
- Describe table: ~200-400ms
- Row count: ~100-300ms

### Resource Usage

- CPU: 0.5 cores per concurrent query
- Memory: 512MB - 1GB
- Network: Variable (depends on result size)

### Optimization Tips

- Use TOP N clauses to limit result sets
- Create indexes on frequently queried columns
- Use `max_rows` parameter to prevent large result sets
- Increase `DEFAULT_QUERY_TIMEOUT` for complex queries

---

## Deployment

### Azure Container Apps

The SQL Server MCP server is automatically deployed via `deploy-mcp-servers.sh`:

```bash
./scripts/deploy-mcp-servers.sh \
  "sql-server" \
  "myproject" \
  "dev" \
  "rg-myproject-dev" \
  "eastus" \
  "$CONTAINER_APPS_ENV_ID" \
  "$ACR_LOGIN_SERVER" \
  "$APP_INSIGHTS_CONN_STRING" \
  "$KEY_VAULT_NAME"
```

### Scaling Configuration

- Min replicas: 1
- Max replicas: 3
- CPU: 0.5 cores
- Memory: 1.0Gi

---

## Troubleshooting

### Connection Fails

**Check SQL Server firewall rules:**

```bash
az sql server firewall-rule list \
  --server myserver \
  --resource-group rg-myproject-dev
```

**Add Container Apps outbound IP:**

```bash
az sql server firewall-rule create \
  --server myserver \
  --resource-group rg-myproject-dev \
  --name AllowContainerApps \
  --start-ip-address 20.1.2.3 \
  --end-ip-address 20.1.2.10
```

### Query Timeout

**Increase timeout:**

```bash
az containerapp update \
  --name mcp-sql-server-myproject-dev \
  --resource-group rg-myproject-dev \
  --set-env-vars DEFAULT_QUERY_TIMEOUT=60
```

### ODBC Driver Missing

**Verify driver installation:**

```bash
docker run -it mcp-sql-server:latest /bin/bash

# Inside container
odbcinst -j
```

---

## Best Practices

### Query Optimization

- Always use TOP N clauses for exploratory queries
- Filter early with WHERE clauses
- Use indexes on frequently queried columns
- Monitor query performance via Application Insights

### Security

- Store passwords in Azure Key Vault, not environment variables
- Use managed identity for Azure SQL when possible
- Limit `MAX_ROWS` to prevent denial-of-service
- Monitor query patterns for anomalies

### Data Privacy

- Never log query results containing sensitive data
- Use column-level encryption for PII/PHI data
- Implement row-level security in SQL Server
- Audit all data access via Application Insights

---

## Limitations

- Read-only access (SELECT only)
- Maximum 1000 rows per query (configurable)
- Query timeout: 30 seconds (configurable)
- No stored procedure execution
- No transaction support
- Single database connection per request

---

## References

- [pyodbc Documentation](https://github.com/mkleehammer/pyodbc/wiki)
- [SQLAlchemy Documentation](https://docs.sqlalchemy.org/)
- [Azure SQL Database](https://learn.microsoft.com/azure/azure-sql/database/)
- [MCP Security Hardening Guide](../docs/MCP_SECURITY_HARDENING.md)

---

**Last Updated:** December 1, 2025  
**Maintainer:** AI Landing Zone Team
