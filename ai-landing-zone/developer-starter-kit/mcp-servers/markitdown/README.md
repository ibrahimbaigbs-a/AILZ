# MarkItDown MCP Server

**Version:** 1.0.0  
**Purpose:** Convert documents (PDF, DOCX, PPTX, HTML, Excel) to Markdown format  
**Port:** 8080

---

## Overview

The MarkItDown MCP Server provides document conversion capabilities for AI agents, enabling them to process various document formats and extract content in clean Markdown format. This is useful for:

- Document analysis and summarization
- Content extraction from PDFs and Word documents
- Converting presentations to readable text
- Processing HTML content into structured Markdown
- Data extraction from Excel spreadsheets

---

## Supported Formats

| Extension | Format              | Use Case                      |
| --------- | ------------------- | ----------------------------- |
| `.pdf`    | PDF                 | Reports, articles, books      |
| `.docx`   | Microsoft Word      | Documents, contracts, letters |
| `.doc`    | Word (legacy)       | Older documents               |
| `.pptx`   | PowerPoint          | Presentations, slides         |
| `.ppt`    | PowerPoint (legacy) | Older presentations           |
| `.html`   | HTML                | Web pages, emails             |
| `.htm`    | HTML                | Web content                   |
| `.xlsx`   | Excel               | Spreadsheets, tables          |
| `.xls`    | Excel (legacy)      | Older spreadsheets            |

---

## Available Tools

### 1. `convert_to_markdown`

Convert a document to Markdown format.

**Parameters:**

- `file_url` (string, optional): URL of the document to download and convert
- `file_base64` (string, optional): Base64-encoded document content
- `file_extension` (string, required): File extension (e.g., `.pdf`, `.docx`)

**Note:** Must provide either `file_url` OR `file_base64`.

**Example Request:**

```json
{
  "tool": "convert_to_markdown",
  "parameters": {
    "file_url": "https://example.com/document.pdf",
    "file_extension": ".pdf"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "markdown": "# Document Title\n\nDocument content in Markdown...",
  "format": "PDF",
  "length": 1234,
  "file_extension": ".pdf"
}
```

### 2. `list_supported_formats`

List all supported document formats.

**Parameters:** None

**Example Request:**

```json
{
  "tool": "list_supported_formats",
  "parameters": {}
}
```

**Example Response:**

```json
{
  "success": true,
  "formats": [
    { "extension": ".pdf", "description": "PDF" },
    { "extension": ".docx", "description": "Microsoft Word" }
  ],
  "count": 9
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
  "server": "markitdown-mcp",
  "version": "1.0.0",
  "supported_formats": [".pdf", ".docx", ".pptx", ".html", ".xlsx"]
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

| Variable                                | Description            | Required | Default      |
| --------------------------------------- | ---------------------- | -------- | ------------ |
| `MCP_SERVER_NAME`                       | Server identifier      | No       | `markitdown` |
| `MCP_HOST`                              | Bind address           | No       | `0.0.0.0`    |
| `MCP_PORT`                              | Port number            | No       | `8080`       |
| `ENVIRONMENT`                           | Deployment environment | No       | `dev`        |
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | Application Insights   | No       | None         |

---

## Local Development

### Build Docker Image

```bash
docker build -t mcp-markitdown:latest .
```

### Run Locally

```bash
docker run -p 8080:8080 \
  -e MCP_SERVER_NAME=markitdown \
  -e ENVIRONMENT=dev \
  mcp-markitdown:latest
```

### Test Health Endpoint

```bash
curl http://localhost:8080/health
```

### Test Conversion (Base64)

```bash
# Encode a file to base64
base64 -i document.pdf > encoded.txt

# Call conversion API
curl -X POST http://localhost:8080/mcp/tools/call \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "convert_to_markdown",
    "parameters": {
      "file_base64": "'$(cat encoded.txt)'",
      "file_extension": ".pdf"
    }
  }'
```

---

## Usage Examples

### Example 1: Convert PDF from URL

**Agent Prompt:**

```
Convert this PDF report to Markdown: https://example.com/report.pdf
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="markitdown",
    tool="convert_to_markdown",
    parameters={
        "file_url": "https://example.com/report.pdf",
        "file_extension": ".pdf"
    }
)

markdown_content = result['markdown']
```

### Example 2: Convert Word Document (Base64)

**Agent Prompt:**

```
Extract content from this Word document: [uploaded file]
```

**MCP Tool Call:**

```python
import base64

# Read and encode file
with open("document.docx", "rb") as f:
    file_base64 = base64.b64encode(f.read()).decode('utf-8')

result = mcp_client.call_tool(
    server="markitdown",
    tool="convert_to_markdown",
    parameters={
        "file_base64": file_base64,
        "file_extension": ".docx"
    }
)

markdown_content = result['markdown']
```

### Example 3: List Supported Formats

**Agent Prompt:**

```
What document types can you convert to Markdown?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="markitdown",
    tool="list_supported_formats",
    parameters={}
)

formats = result['formats']
# Returns: [{"extension": ".pdf", "description": "PDF"}, ...]
```

---

## Monitoring & Logging

### Application Insights Integration

All tool calls are logged to Application Insights with:

- Tool name and parameters (excluding file content)
- Execution duration
- Success/failure status
- Result size

**Example Query (KQL):**

```kusto
traces
| where customDimensions.mcp_server == "markitdown"
| where customDimensions.event_type == "tool_call"
| summarize
    TotalConversions = count(),
    AvgDuration = avg(toreal(customDimensions.duration_ms))
    by tostring(customDimensions.file_extension)
```

---

## Error Handling

### Common Errors

**1. Unsupported Format**

```json
{
  "error": "Unsupported format: .txt. Supported: ['.pdf', '.docx', ...]"
}
```

**Solution:** Use a supported file extension.

**2. Missing Parameters**

```json
{
  "error": "Either file_url or file_base64 parameter is required"
}
```

**Solution:** Provide file content via URL or base64.

**3. Download Failed**

```json
{
  "error": "HTTPSConnectionPool(...): Max retries exceeded"
}
```

**Solution:** Check URL accessibility and network connectivity.

---

## Security Considerations

### Data Privacy

- Temporary files are automatically deleted after conversion
- No file content is logged (only metadata)
- Supports Azure Key Vault for secret management (if needed)

### Network Security

- HTTPS enforced for all external file downloads
- TLS 1.2+ required
- Rate limiting recommended (100 requests/minute)

### Resource Limits

- Maximum file size: 50MB (recommended)
- Conversion timeout: 30 seconds
- Temporary file cleanup: automatic

---

## Performance

### Typical Conversion Times

- PDF (10 pages): ~2-3 seconds
- DOCX (20 pages): ~1-2 seconds
- PPTX (30 slides): ~3-5 seconds
- HTML (large page): ~1 second
- Excel (100 rows): ~1-2 seconds

### Resource Usage

- CPU: 0.5 cores (base)
- Memory: 512MB - 1GB
- Storage: 100MB (temporary files)

---

## Deployment

### Azure Container Apps

The MarkItDown MCP server is automatically deployed via `deploy-mcp-servers.sh`:

```bash
./scripts/deploy-mcp-servers.sh \
  "markitdown" \
  "myproject" \
  "dev" \
  "rg-myproject-dev" \
  "eastus" \
  "$CONTAINER_APPS_ENV_ID" \
  "$ACR_LOGIN_SERVER" \
  "$APP_INSIGHTS_CONN_STRING"
```

### Scaling Configuration

- Min replicas: 1
- Max replicas: 3
- CPU: 0.5 cores
- Memory: 1.0Gi

---

## Troubleshooting

### Container Won't Start

**Check logs:**

```bash
az containerapp logs show \
  --name mcp-markitdown-myproject-dev \
  --resource-group rg-myproject-dev \
  --tail 50
```

### Conversion Fails

**Test locally:**

```bash
# Run Docker container locally
docker run -it mcp-markitdown:latest /bin/bash

# Test conversion manually
python -c "from markitdown import MarkItDown; print(MarkItDown().convert('test.pdf'))"
```

### High Memory Usage

**Reduce file size or increase memory:**

```bash
az containerapp update \
  --name mcp-markitdown-myproject-dev \
  --resource-group rg-myproject-dev \
  --memory 2.0Gi
```

---

## References

- [MarkItDown Library](https://github.com/microsoft/markitdown)
- [Flask Documentation](https://flask.palletsprojects.com/)
- [Azure Container Apps](https://learn.microsoft.com/azure/container-apps/)
- [MCP Security Hardening Guide](../docs/MCP_SECURITY_HARDENING.md)

---

**Last Updated:** December 1, 2025  
**Maintainer:** AI Landing Zone Team
