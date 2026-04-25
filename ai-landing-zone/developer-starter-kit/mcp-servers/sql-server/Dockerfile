# SQL Server MCP Server
# Database queries and schema inspection

FROM python:3.11-slim

# Set working directory
WORKDIR /app

# Install system dependencies for SQL Server drivers
RUN apt-get update && apt-get install -y \
    curl \
    apt-transport-https \
    gnupg \
    unixodbc \
    unixodbc-dev \
    && curl https://packages.microsoft.com/keys/microsoft.asc | apt-key add - \
    && curl https://packages.microsoft.com/config/debian/11/prod.list > /etc/apt/sources.list.d/mssql-release.list \
    && apt-get update \
    && ACCEPT_EULA=Y apt-get install -y msodbcsql18 \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements first for better caching
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY main.py .
COPY ../common/keyvault_client.py ./common/

# Set environment variables
ENV PYTHONUNBUFFERED=1 \
    MCP_SERVER_NAME=sql-server \
    MCP_HOST=0.0.0.0 \
    MCP_PORT=8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import requests; requests.get('http://localhost:8080/health').raise_for_status()"

# Expose port
EXPOSE 8080

# Run the application
CMD ["python", "main.py"]
