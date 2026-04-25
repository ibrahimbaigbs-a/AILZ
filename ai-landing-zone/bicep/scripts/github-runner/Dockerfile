# GitHub Actions Runner for Azure Container Apps Jobs
# AI Landing Zone - Serverless Self-Hosted Runner
# 
# This Dockerfile creates a GitHub Actions runner that executes as an
# ephemeral Container Apps Job, scaling to zero when idle.
#
# Included tools:
# - Azure CLI (for Azure deployments)
# - Bicep CLI (for Bicep deployments)
# - Terraform (for Terraform deployments)
# - Python 3 + pip (for Checkov, scripts)
# - Git, curl, jq (common utilities)
# - PowerShell (for cross-platform scripts)

FROM mcr.microsoft.com/dotnet/runtime-deps:8.0-jammy AS base

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive
ENV RUNNER_ALLOW_RUNASROOT=1
ENV DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1

# Install base dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    wget \
    jq \
    git \
    unzip \
    zip \
    libicu-dev \
    libssl-dev \
    sudo \
    gnupg \
    lsb-release \
    software-properties-common \
    apt-transport-https \
    && rm -rf /var/lib/apt/lists/*

# Install Azure CLI
RUN curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Install Bicep CLI via Azure CLI
RUN az bicep install

# Install Terraform
ARG TERRAFORM_VERSION=1.9.8
RUN curl -fsSL https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip -o terraform.zip \
    && unzip terraform.zip \
    && mv terraform /usr/local/bin/ \
    && rm terraform.zip \
    && terraform version

# Install Python 3 and pip
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    python3-venv \
    && rm -rf /var/lib/apt/lists/*

# Install Python packages for security scanning and Azure SDK
RUN pip3 install --no-cache-dir \
    checkov \
    azure-identity \
    azure-mgmt-resource \
    azure-mgmt-storage \
    pyyaml \
    requests

# Install PowerShell
RUN curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor -o /usr/share/keyrings/microsoft-archive-keyring.gpg \
    && echo "deb [arch=amd64 signed-by=/usr/share/keyrings/microsoft-archive-keyring.gpg] https://packages.microsoft.com/repos/microsoft-ubuntu-jammy-prod jammy main" > /etc/apt/sources.list.d/microsoft.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends powershell \
    && rm -rf /var/lib/apt/lists/*

# Install GitHub CLI (useful for workflow automation)
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg \
    && chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/*

# Create runner user and directory
RUN useradd -m -s /bin/bash runner \
    && echo "runner ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Create runner directory
RUN mkdir -p /home/runner/actions-runner \
    && chown -R runner:runner /home/runner

WORKDIR /home/runner/actions-runner

# Download and install GitHub Actions runner
# Version is parameterized for easy updates
ARG RUNNER_VERSION=2.321.0
RUN curl -fsSL https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz -o runner.tar.gz \
    && tar xzf runner.tar.gz \
    && rm runner.tar.gz \
    && ./bin/installdependencies.sh \
    && chown -R runner:runner /home/runner/actions-runner

# Copy entrypoint script
COPY entrypoint.sh /home/runner/actions-runner/entrypoint.sh
RUN chmod +x /home/runner/actions-runner/entrypoint.sh \
    && chown runner:runner /home/runner/actions-runner/entrypoint.sh

# Switch to runner user
USER runner

# Labels for container metadata
LABEL org.opencontainers.image.title="AI Landing Zone GitHub Runner"
LABEL org.opencontainers.image.description="Ephemeral GitHub Actions runner for Azure Container Apps Jobs"
LABEL org.opencontainers.image.source="https://github.com/mcaps-microsoft/ai-first-migrate-agents"
LABEL org.opencontainers.image.version="${RUNNER_VERSION}"

ENTRYPOINT ["/home/runner/actions-runner/entrypoint.sh"]
