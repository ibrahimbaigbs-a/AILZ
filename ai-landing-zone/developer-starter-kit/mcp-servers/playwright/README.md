# Playwright MCP Server

**Version:** 1.0.0  
**Purpose:** Web automation, screenshots, scraping, and testing  
**Port:** 8080

---

## Overview

The Playwright MCP Server provides browser automation capabilities for AI agents, enabling them to interact with web pages, capture screenshots, extract content, and execute JavaScript. This is useful for:

- Automated web testing and quality assurance
- Dynamic content scraping from JavaScript-heavy sites
- Screenshot capture for documentation or monitoring
- Web application interaction and data extraction
- Automated form filling and submission

---

## Supported Browsers

| Browser    | Description            | Use Case                        |
| ---------- | ---------------------- | ------------------------------- |
| `chromium` | Google Chrome/Chromium | General purpose (default)       |
| `firefox`  | Mozilla Firefox        | Cross-browser testing           |
| `webkit`   | Safari WebKit          | iOS/macOS compatibility testing |

---

## Available Tools

### 1. `take_screenshot`

Capture a screenshot of a web page.

**Parameters:**

- `url` (string, required): URL of the page to screenshot
- `browser` (string, optional): Browser type - `chromium`, `firefox`, or `webkit` (default: `chromium`)
- `full_page` (boolean, optional): Capture full scrollable page (default: `false`)
- `wait_for_selector` (string, optional): CSS selector to wait for before screenshot

**Example Request:**

```json
{
  "tool": "take_screenshot",
  "parameters": {
    "url": "https://example.com",
    "full_page": true,
    "browser": "chromium"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "screenshot": "iVBORw0KGgoAAAANSUhEUgAA...",
  "format": "png",
  "size": 123456,
  "full_page": true,
  "browser": "chromium",
  "url": "https://example.com"
}
```

### 2. `get_page_content`

Extract HTML content and text from a web page.

**Parameters:**

- `url` (string, required): URL of the page to scrape
- `browser` (string, optional): Browser type (default: `chromium`)
- `wait_for_selector` (string, optional): CSS selector to wait for before extracting
- `extract_text_only` (boolean, optional): Return only text content, no HTML (default: `false`)

**Example Request:**

```json
{
  "tool": "get_page_content",
  "parameters": {
    "url": "https://example.com/article",
    "extract_text_only": true
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "url": "https://example.com/article",
  "title": "Article Title",
  "text": "Article content...",
  "length": 5432,
  "browser": "chromium"
}
```

### 3. `execute_javascript`

Execute JavaScript code on a web page and return the result.

**Parameters:**

- `url` (string, required): URL of the page
- `script` (string, required): JavaScript code to execute
- `browser` (string, optional): Browser type (default: `chromium`)

**Example Request:**

```json
{
  "tool": "execute_javascript",
  "parameters": {
    "url": "https://example.com",
    "script": "document.querySelectorAll('a').length"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "result": 42,
  "url": "https://example.com",
  "browser": "chromium"
}
```

### 4. `click_element`

Click an element on a web page and return the resulting URL.

**Parameters:**

- `url` (string, required): URL of the page
- `selector` (string, required): CSS selector of element to click
- `browser` (string, optional): Browser type (default: `chromium`)

**Example Request:**

```json
{
  "tool": "click_element",
  "parameters": {
    "url": "https://example.com",
    "selector": "#submit-button"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "clicked": "#submit-button",
  "original_url": "https://example.com",
  "current_url": "https://example.com/success",
  "browser": "chromium"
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
  "server": "playwright-mcp",
  "version": "1.0.0",
  "browsers": ["chromium", "firefox", "webkit"],
  "rate_limit": "100/min"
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

| Variable                                | Description            | Required | Default          |
| --------------------------------------- | ---------------------- | -------- | ---------------- |
| `MCP_SERVER_NAME`                       | Server identifier      | No       | `playwright`     |
| `MCP_HOST`                              | Bind address           | No       | `0.0.0.0`        |
| `MCP_PORT`                              | Port number            | No       | `8080`           |
| `ENVIRONMENT`                           | Deployment environment | No       | `dev`            |
| `MAX_REQUESTS_PER_MINUTE`               | Rate limit             | No       | `100`            |
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | Application Insights   | No       | None             |
| `PLAYWRIGHT_BROWSERS_PATH`              | Browser binaries path  | No       | `/ms-playwright` |

---

## Local Development

### Build Docker Image

```bash
docker build -t mcp-playwright:latest .
```

### Run Locally

```bash
docker run -p 8080:8080 \
  -e MCP_SERVER_NAME=playwright \
  -e ENVIRONMENT=dev \
  -e MAX_REQUESTS_PER_MINUTE=100 \
  mcp-playwright:latest
```

### Test Health Endpoint

```bash
curl http://localhost:8080/health
```

### Test Screenshot Tool

```bash
curl -X POST http://localhost:8080/mcp/tools/call \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "take_screenshot",
    "parameters": {
      "url": "https://example.com",
      "full_page": true
    }
  }'
```

---

## Usage Examples

### Example 1: Screenshot Web Page

**Agent Prompt:**

```
Take a screenshot of https://microsoft.com
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="playwright",
    tool="take_screenshot",
    parameters={
        "url": "https://microsoft.com",
        "full_page": True
    }
)

screenshot_base64 = result['screenshot']
# Decode and save: base64.b64decode(screenshot_base64)
```

### Example 2: Scrape Dynamic Content

**Agent Prompt:**

```
Extract the main article text from https://news.example.com/article
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="playwright",
    tool="get_page_content",
    parameters={
        "url": "https://news.example.com/article",
        "wait_for_selector": "article.main-content",
        "extract_text_only": True
    }
)

article_text = result['text']
```

### Example 3: Execute JavaScript

**Agent Prompt:**

```
Count how many links are on https://example.com
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="playwright",
    tool="execute_javascript",
    parameters={
        "url": "https://example.com",
        "script": "document.querySelectorAll('a').length"
    }
)

link_count = result['result']
```

### Example 4: Automate Form Submission

**Agent Prompt:**

```
Click the search button on https://example.com
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="playwright",
    tool="click_element",
    parameters={
        "url": "https://example.com",
        "selector": "#search-button"
    }
)

redirected_url = result['current_url']
```

---

## Monitoring & Logging

### Application Insights Integration

All tool calls are logged to Application Insights with:

- Tool name and URL (no sensitive data)
- Execution duration
- Success/failure status
- Browser type

**Example Query (KQL):**

```kusto
traces
| where customDimensions.mcp_server == "playwright"
| where customDimensions.event_type == "tool_call"
| summarize
    TotalAutomations = count(),
    AvgDuration = avg(toreal(customDimensions.duration_ms))
    by tostring(customDimensions.tool_name)
```

---

## Error Handling

### Common Errors

**1. Invalid Browser Type**

```json
{
  "error": "Invalid browser type: safari. Use: ['chromium', 'firefox', 'webkit']"
}
```

**Solution:** Use a supported browser type.

**2. Element Not Found**

```json
{
  "error": "Timeout 10000ms exceeded waiting for selector \"#missing-element\""
}
```

**Solution:** Check CSS selector accuracy or increase timeout.

**3. Page Load Timeout**

```json
{
  "error": "Timeout 30000ms exceeded during page.goto"
}
```

**Solution:** Check URL accessibility or network connectivity.

---

## Security Considerations

### Rate Limiting

- Default: 100 requests/minute per server instance
- Configurable via `MAX_REQUESTS_PER_MINUTE` environment variable
- Prevents resource exhaustion attacks

### Content Security

- User-Agent set to standard browser signature
- No cookie persistence across requests
- JavaScript execution sandboxed within browser context
- Temporary files automatically deleted

### Network Security

- HTTPS enforced for external URLs
- TLS 1.2+ required
- No proxy bypass allowed
- Outbound firewall rules recommended

---

## Performance

### Typical Operation Times

- Screenshot (simple page): ~2-3 seconds
- Screenshot (full page, complex): ~5-8 seconds
- Content extraction: ~1-2 seconds
- JavaScript execution: ~0.5-1 second
- Element click: ~1-2 seconds

### Resource Usage

- CPU: 1-2 cores per concurrent operation
- Memory: 512MB - 2GB (browser instances)
- Storage: 500MB (browser binaries)
- Network: Variable (depends on page size)

### Scaling Recommendations

- Max concurrent operations: 3-5 per instance
- Recommended replicas: 2-3 for high availability
- CPU allocation: 2 cores minimum
- Memory allocation: 2GB minimum

---

## Deployment

### Azure Container Apps

The Playwright MCP server is automatically deployed via `deploy-mcp-servers.sh`:

```bash
./scripts/deploy-mcp-servers.sh \
  "playwright" \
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
- Max replicas: 5
- CPU: 2.0 cores
- Memory: 2.0Gi

---

## Troubleshooting

### Browser Fails to Launch

**Check Playwright installation:**

```bash
az containerapp logs show \
  --name mcp-playwright-myproject-dev \
  --resource-group rg-myproject-dev \
  --tail 50
```

**Verify browsers installed:**

```bash
# Inside container
python -m playwright install --help
```

### High Memory Usage

**Increase memory allocation:**

```bash
az containerapp update \
  --name mcp-playwright-myproject-dev \
  --resource-group rg-myproject-dev \
  --memory 4.0Gi
```

### Screenshots Failing

**Test locally with Docker:**

```bash
docker run -it mcp-playwright:latest /bin/bash

# Inside container
python -c "
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page()
    page.goto('https://example.com')
    page.screenshot(path='test.png')
    browser.close()
"
```

---

## Best Practices

### Screenshot Capture

- Use `wait_for_selector` for dynamic content to ensure page is fully loaded
- Set `full_page: false` for faster captures when only viewport needed
- Consider network idle state for JavaScript-heavy sites

### Content Scraping

- Always use `wait_for_selector` for dynamic/AJAX content
- Extract text only when HTML structure not needed
- Respect robots.txt and rate limiting

### JavaScript Execution

- Sanitize user-provided scripts to prevent injection
- Use try-catch in JavaScript for error handling
- Limit execution time to prevent infinite loops

### Browser Selection

- Use `chromium` for general automation (fastest)
- Use `firefox` for cross-browser validation
- Use `webkit` for iOS/macOS-specific behavior testing

---

## Limitations

- Maximum page load timeout: 30 seconds
- Maximum selector wait timeout: 10 seconds
- Browser instances are stateless (no session persistence)
- No support for browser extensions
- No support for file downloads (in current version)
- No support for multi-page workflows (use multiple calls)

---

## References

- [Playwright Documentation](https://playwright.dev/python/)
- [Azure Container Apps](https://learn.microsoft.com/azure/container-apps/)
- [MCP Security Hardening Guide](../docs/MCP_SECURITY_HARDENING.md)
- [Playwright Best Practices](https://playwright.dev/python/docs/best-practices)

---

**Last Updated:** December 1, 2025  
**Maintainer:** AI Landing Zone Team
