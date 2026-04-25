# Terraform MCP Server
# Infrastructure as Code operations and state inspection

FROM hashicorp/terraform:1.6.6

# Install Python and dependencies
RUN apk add --no-cache \
    python3 \
    py3-pip \
    bash \
    curl

# Set working directory
WORKDIR /app

# Copy requirements first for better caching
COPY requirements.txt .

# Install Python dependencies
RUN pip3 install --no-cache-dir -r requirements.txt --break-system-packages

# Copy application code
COPY main.py .
COPY ../common/keyvault_client.py ./common/

# Create directories for Terraform workspaces
RUN mkdir -p /tmp/terraform-workspaces

# Set environment variables
ENV PYTHONUNBUFFERED=1 \
    MCP_SERVER_NAME=terraform \
    MCP_HOST=0.0.0.0 \
    MCP_PORT=8080 \
    TF_IN_AUTOMATION=1 \
    TF_CLI_ARGS=-no-color

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python3 -c "import requests; requests.get('http://localhost:8080/health').raise_for_status()"

# Expose port
EXPOSE 8080

# Run the application
CMD ["python3", "main.py"]
