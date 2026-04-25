# Official Microsoft Azure DevOps MCP Server - Container Wrapper
# Uses official @azure-devops/mcp npm package
# Repository: https://github.com/microsoft/azure-devops-mcp

FROM node:20-slim

WORKDIR /app

# Install dependencies for Azure CLI (optional, for azcli auth)
RUN apt-get update && apt-get install -y \
    curl \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Copy package files
COPY package.json .

# Install Node.js dependencies (official @azure-devops/mcp)
RUN npm install

# Copy wrapper script
COPY index.js .

# Expose health check port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/health || exit 1

# Run the wrapper which starts official @azure-devops/mcp
CMD ["node", "index.js"]

