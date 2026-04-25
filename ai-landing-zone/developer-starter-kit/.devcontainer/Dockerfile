# syntax=docker/dockerfile:1
FROM mcr.microsoft.com/devcontainers/python:1-3.11-bullseye

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# Install system dependencies
RUN apt-get update && apt-get install -y \
    build-essential \
    curl \
    wget \
    git \
    vim \
    nano \
    ca-certificates \
    gnupg \
    lsb-release \
    jq \
    zip \
    unzip \
    software-properties-common \
    apt-transport-https \
    && rm -rf /var/lib/apt/lists/*

# Install Foundry Local CLI (simulated - replace with actual installation when available)
# Note: This is a placeholder as Foundry Local may have different installation methods
RUN echo '#!/bin/bash\necho "Foundry Local CLI v1.0.0"\necho "Note: Install actual Foundry Local CLI using official method"' > /usr/local/bin/foundrylocal \
    && chmod +x /usr/local/bin/foundrylocal

# Install Python packages globally for base environment
RUN pip install --upgrade pip setuptools wheel

# Install essential Python packages
RUN pip install \
    black \
    flake8 \
    pylint \
    pytest \
    pytest-cov \
    pytest-asyncio \
    ipython \
    ipykernel \
    jupyter \
    jupyterlab \
    python-dotenv \
    requests \
    aiohttp \
    pydantic \
    pyyaml

# Install Microsoft Agent Framework (with --pre flag for prerelease)
RUN pip install agent-framework-azure-ai --pre

# Install Azure SDK packages
RUN pip install \
    azure-identity \
    azure-keyvault-secrets \
    azure-storage-blob \
    azure-cosmos \
    azure-ai-evaluation \
    azure-monitor-opentelemetry

# Install OpenTelemetry packages
RUN pip install \
    opentelemetry-api \
    opentelemetry-sdk \
    opentelemetry-instrumentation

# Create workspace directory
RUN mkdir -p /workspace

# Set working directory
WORKDIR /workspace

# Switch to vscode user for post-install steps
USER vscode

# Create directories for models and cache
RUN mkdir -p /home/vscode/.foundry/models \
    && mkdir -p /home/vscode/.azure \
    && mkdir -p /home/vscode/.cache/pip

# Configure git (placeholder - users should customize)
RUN git config --global init.defaultBranch main \
    && git config --global core.autocrlf input

# Switch back to root for final setup
USER root

# Clean up
RUN apt-get clean && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Set the default user back to vscode
USER vscode

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD python --version || exit 1

# Default command
CMD ["/bin/bash"]
