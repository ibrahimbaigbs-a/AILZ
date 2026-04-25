# Official GitHub MCP Server - Container Wrapper
# Base image: Official GitHub MCP Server from GitHub Container Registry
# Repository: https://github.com/github/github-mcp-server
# Image: ghcr.io/github/github-mcp-server

FROM ghcr.io/github/github-mcp-server:latest AS github-mcp

# Build Node.js wrapper layer
FROM node:20-slim

WORKDIR /app

# Copy official GitHub MCP Server binary from official image
COPY --from=github-mcp /usr/local/bin/github-mcp-server /usr/local/bin/github-mcp-server

# Install curl for health checks
RUN apt-get update && apt-get install -y \
    curl \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Copy wrapper script
COPY index.js .

# Expose health check port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/health || exit 1

# Run the wrapper which starts official GitHub MCP Server
CMD ["node", "index.js"]
