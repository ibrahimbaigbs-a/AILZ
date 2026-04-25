#!/usr/bin/env node

/**
 * GitHub MCP Server - Container Wrapper for Azure Container Apps
 *
 * This wrapper runs the official GitHub MCP Server Docker image
 * (ghcr.io/github/github-mcp-server) with an HTTP health check endpoint
 * for Azure Container Apps compatibility.
 *
 * Official GitHub MCP Server: https://github.com/github/github-mcp-server
 *
 * Features:
 * - Spawns official GitHub MCP Server as child process (stdio transport)
 * - Provides HTTP health check server on port 8080
 * - Supports GitHub Enterprise Server and GitHub Enterprise Cloud
 * - Configurable toolsets and read-only mode
 * - Automatic graceful shutdown handling
 */

import { spawn } from "child_process";
import { createServer } from "http";

// Environment variables
const GITHUB_PERSONAL_ACCESS_TOKEN =
  process.env.GITHUB_PERSONAL_ACCESS_TOKEN || process.env.GITHUB_TOKEN;
const GITHUB_HOST = process.env.GITHUB_HOST; // Optional: For GHES or GHE Cloud (e.g., https://github.example.com)
const GITHUB_TOOLSETS = process.env.GITHUB_TOOLSETS || "default"; // default, all, or comma-separated list
const GITHUB_TOOLS = process.env.GITHUB_TOOLS; // Optional: Specific tools to enable
const GITHUB_READ_ONLY =
  process.env.GITHUB_READ_ONLY === "1" ||
  process.env.GITHUB_READ_ONLY === "true";
const GITHUB_LOCKDOWN_MODE =
  process.env.GITHUB_LOCKDOWN_MODE === "1" ||
  process.env.GITHUB_LOCKDOWN_MODE === "true";
const GITHUB_DYNAMIC_TOOLSETS =
  process.env.GITHUB_DYNAMIC_TOOLSETS === "1" ||
  process.env.GITHUB_DYNAMIC_TOOLSETS === "true";
const LOG_LEVEL = process.env.LOG_LEVEL || "info";
const HEALTH_CHECK_PORT = parseInt(process.env.HEALTH_CHECK_PORT || "8080", 10);

// Validation
if (!GITHUB_PERSONAL_ACCESS_TOKEN) {
  console.error(
    "❌ ERROR: GITHUB_PERSONAL_ACCESS_TOKEN environment variable is required"
  );
  process.exit(1);
}

console.log("🚀 Starting GitHub MCP Server (Official) Container Wrapper");
console.log(`📦 Official Image: ghcr.io/github/github-mcp-server`);
console.log(`🔧 Toolsets: ${GITHUB_TOOLSETS}`);
console.log(`🔒 Read-only mode: ${GITHUB_READ_ONLY ? "enabled" : "disabled"}`);
console.log(
  `🔐 Lockdown mode: ${GITHUB_LOCKDOWN_MODE ? "enabled" : "disabled"}`
);
console.log(`🔌 Health check port: ${HEALTH_CHECK_PORT}`);

// Build command arguments for official GitHub MCP Server
const mcpArgs = ["stdio"]; // Use stdio transport

if (GITHUB_TOOLSETS && GITHUB_TOOLSETS !== "default") {
  mcpArgs.push("--toolsets", GITHUB_TOOLSETS);
}

if (GITHUB_TOOLS) {
  mcpArgs.push("--tools", GITHUB_TOOLS);
}

if (GITHUB_READ_ONLY) {
  mcpArgs.push("--read-only");
}

if (GITHUB_LOCKDOWN_MODE) {
  mcpArgs.push("--lockdown-mode");
}

if (GITHUB_DYNAMIC_TOOLSETS) {
  mcpArgs.push("--dynamic-toolsets");
}

if (GITHUB_HOST) {
  mcpArgs.push("--gh-host", GITHUB_HOST);
}

// Environment variables for MCP process
const mcpEnv = {
  ...process.env,
  GITHUB_PERSONAL_ACCESS_TOKEN,
  LOG_LEVEL,
};

if (GITHUB_HOST) {
  mcpEnv.GITHUB_HOST = GITHUB_HOST;
}

console.log(`📋 MCP Command: github-mcp-server ${mcpArgs.join(" ")}`);

// Spawn official GitHub MCP Server process
const mcpProcess = spawn("github-mcp-server", mcpArgs, {
  env: mcpEnv,
  stdio: ["inherit", "inherit", "inherit"], // Pass through stdin, stdout, stderr
});

// Handle MCP process events
mcpProcess.on("error", (error) => {
  console.error(`❌ Failed to start GitHub MCP Server: ${error.message}`);
  process.exit(1);
});

mcpProcess.on("exit", (code, signal) => {
  if (code !== null) {
    console.log(`⚠️  GitHub MCP Server exited with code ${code}`);
  } else if (signal !== null) {
    console.log(`⚠️  GitHub MCP Server killed with signal ${signal}`);
  }
  process.exit(code || 0);
});

// Create HTTP health check server for Azure Container Apps
const healthServer = createServer((req, res) => {
  if (req.url === "/health" || req.url === "/healthz") {
    // Check if MCP process is still running
    if (mcpProcess.killed || mcpProcess.exitCode !== null) {
      res.writeHead(503, { "Content-Type": "application/json" });
      res.end(
        JSON.stringify({
          status: "unhealthy",
          service: "GitHub MCP Server (Official)",
          error: "MCP process not running",
          timestamp: new Date().toISOString(),
        })
      );
    } else {
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(
        JSON.stringify({
          status: "healthy",
          service: "GitHub MCP Server (Official)",
          version: "latest",
          toolsets: GITHUB_TOOLSETS,
          read_only: GITHUB_READ_ONLY,
          lockdown_mode: GITHUB_LOCKDOWN_MODE,
          github_host: GITHUB_HOST || "https://github.com",
          timestamp: new Date().toISOString(),
        })
      );
    }
  } else {
    res.writeHead(404, { "Content-Type": "application/json" });
    res.end(
      JSON.stringify({
        error: "Not Found",
        message: "Health check available at /health or /healthz",
      })
    );
  }
});

healthServer.listen(HEALTH_CHECK_PORT, "0.0.0.0", () => {
  console.log(`✅ Health check server listening on port ${HEALTH_CHECK_PORT}`);
  console.log(`💚 GitHub MCP Server is ready`);
});

// Graceful shutdown handlers
const shutdown = (signal) => {
  console.log(`\n⚠️  Received ${signal}, shutting down gracefully...`);

  // Close health check server
  healthServer.close(() => {
    console.log("✅ Health check server closed");
  });

  // Kill MCP process
  if (mcpProcess && !mcpProcess.killed) {
    console.log("⚠️  Stopping GitHub MCP Server process...");
    mcpProcess.kill("SIGTERM");

    // Force kill after 5 seconds
    setTimeout(() => {
      if (!mcpProcess.killed) {
        console.log("⚠️  Force killing GitHub MCP Server process...");
        mcpProcess.kill("SIGKILL");
      }
    }, 5000);
  }
};

process.on("SIGTERM", () => shutdown("SIGTERM"));
process.on("SIGINT", () => shutdown("SIGINT"));

// Handle uncaught errors
process.on("uncaughtException", (error) => {
  console.error("❌ Uncaught Exception:", error);
  shutdown("uncaughtException");
});

process.on("unhandledRejection", (reason, promise) => {
  console.error("❌ Unhandled Rejection at:", promise, "reason:", reason);
  shutdown("unhandledRejection");
});
