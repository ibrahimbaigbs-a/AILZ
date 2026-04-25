#!/usr/bin/env node

/**
 * Azure DevOps MCP Server - Official Microsoft Implementation Wrapper
 *
 * This wrapper starts the official @azure-devops/mcp server from npm.
 * The official package uses stdio transport, but we need to run it as a persistent
 * HTTP service in Azure Container Apps.
 *
 * Official repository: https://github.com/microsoft/azure-devops-mcp
 * Package: @azure-devops/mcp
 *
 * Environment Variables:
 * - ADO_ORG: Azure DevOps organization name (required)
 * - ADO_MCP_AUTH_TOKEN: Personal Access Token for authentication (optional)
 * - LOG_LEVEL: Logging level (default: info)
 * - AUTHENTICATION_TYPE: 'interactive', 'azcli', or 'envvar' (default: azcli)
 */

import { spawn } from "child_process";
import { createServer } from "http";

const ADO_ORG = process.env.ADO_ORG;
const AUTH_TYPE = process.env.AUTHENTICATION_TYPE || "envvar";
const PORT = process.env.MCP_PORT || 8080;
const LOG_LEVEL = process.env.LOG_LEVEL || "info";

if (!ADO_ORG) {
  console.error("❌ ERROR: ADO_ORG environment variable is required");
  process.exit(1);
}

console.log(`🚀 Starting Official Azure DevOps MCP Server`);
console.log(`   Organization: ${ADO_ORG}`);
console.log(`   Authentication: ${AUTH_TYPE}`);
console.log(`   Port: ${PORT}`);
console.log(`   Log Level: ${LOG_LEVEL}`);

// Build command arguments for official MCP server
const args = [
  "-y",
  "@azure-devops/mcp",
  ADO_ORG,
  "--authentication",
  AUTH_TYPE,
];

if (LOG_LEVEL) {
  process.env.LOG_LEVEL = LOG_LEVEL;
}

// For Container Apps, we need to keep the process running
// The official MCP server uses stdio, so we spawn it and keep it alive
const mcpProcess = spawn("npx", args, {
  stdio: "inherit",
  env: {
    ...process.env,
    ADO_MCP_AUTH_TOKEN: process.env.ADO_MCP_AUTH_TOKEN,
  },
});

mcpProcess.on("error", (err) => {
  console.error(`❌ Failed to start Azure DevOps MCP Server: ${err.message}`);
  process.exit(1);
});

mcpProcess.on("exit", (code) => {
  console.log(`Azure DevOps MCP Server exited with code ${code}`);
  process.exit(code || 0);
});

// Health check endpoint for Container Apps
const healthServer = createServer((req, res) => {
  if (req.url === "/health" || req.url === "/healthz") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(
      JSON.stringify({
        status: "healthy",
        service: "Azure DevOps MCP Server (Official)",
        organization: ADO_ORG,
        version: "1.0.0",
        timestamp: new Date().toISOString(),
      })
    );
  } else if (req.url === "/") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(
      JSON.stringify({
        name: "Azure DevOps MCP Server",
        type: "Official Microsoft Implementation",
        repository: "https://github.com/microsoft/azure-devops-mcp",
        package: "@azure-devops/mcp",
        organization: ADO_ORG,
        transport: "stdio",
        note: "This is a wrapper for Container Apps deployment. Use stdio clients to connect.",
      })
    );
  } else {
    res.writeHead(404);
    res.end("Not Found");
  }
});

healthServer.listen(PORT, "0.0.0.0", () => {
  console.log(`✅ Health check server listening on http://0.0.0.0:${PORT}`);
  console.log(
    `✅ Azure DevOps MCP Server running for organization: ${ADO_ORG}`
  );
});

// Graceful shutdown
process.on("SIGTERM", () => {
  console.log("📛 SIGTERM received, shutting down gracefully");
  mcpProcess.kill("SIGTERM");
  healthServer.close();
  process.exit(0);
});

process.on("SIGINT", () => {
  console.log("📛 SIGINT received, shutting down gracefully");
  mcpProcess.kill("SIGINT");
  healthServer.close();
  process.exit(0);
});
