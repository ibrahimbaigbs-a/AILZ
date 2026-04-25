# Playwright MCP Server
# Web automation, testing, and scraping capabilities

FROM mcr.microsoft.com/playwright/python:v1.40.0-jammy

# Set working directory
WORKDIR /app

# Copy requirements first for better caching
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY main.py .
COPY ../common/keyvault_client.py ./common/

# Install Playwright browsers (already in base image, but ensure latest)
RUN python -m playwright install chromium firefox webkit

# Create directories
RUN mkdir -p /tmp/playwright-screenshots /tmp/playwright-downloads

# Set environment variables
ENV PYTHONUNBUFFERED=1 \
    MCP_SERVER_NAME=playwright \
    MCP_HOST=0.0.0.0 \
    MCP_PORT=8080 \
    PLAYWRIGHT_BROWSERS_PATH=/ms-playwright

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=10s --retries=3 \
    CMD python -c "import requests; requests.get('http://localhost:8080/health').raise_for_status()"

# Expose port
EXPOSE 8080

# Run the application
CMD ["python", "main.py"]
