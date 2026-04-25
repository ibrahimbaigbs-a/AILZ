# MarkItDown MCP Server
# Converts documents (PDF, DOCX, PPTX, HTML) to Markdown format

FROM python:3.11-slim

# Set working directory
WORKDIR /app

# Install system dependencies for document conversion
RUN apt-get update && apt-get install -y \
    libmagic1 \
    poppler-utils \
    pandoc \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements first for better caching
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY main.py .
COPY ../common/keyvault_client.py ./common/

# Create directory for temporary file processing
RUN mkdir -p /tmp/markitdown

# Set environment variables
ENV PYTHONUNBUFFERED=1 \
    MCP_SERVER_NAME=markitdown \
    MCP_HOST=0.0.0.0 \
    MCP_PORT=8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import requests; requests.get('http://localhost:8080/health').raise_for_status()"

# Expose port
EXPOSE 8080

# Run the application
CMD ["python", "main.py"]
