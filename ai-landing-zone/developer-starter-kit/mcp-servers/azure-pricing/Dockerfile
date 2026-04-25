# Azure Pricing MCP Server - Dockerfile
FROM python:3.11-slim

WORKDIR /app

# Copy requirements first (for better caching)
COPY requirements.txt .

# Install dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY *.py ./

# Set environment variables
ENV MCP_HOST=0.0.0.0
ENV MCP_PORT=8080
ENV MCP_DEBUG=false
ENV LOG_LEVEL=INFO
ENV CORS_ORIGINS=*

# Expose port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import requests; requests.get('http://localhost:8080/tools', timeout=5)" || exit 1

# Run the application
CMD ["python", "azure_pricing_mcp_server.py"]
