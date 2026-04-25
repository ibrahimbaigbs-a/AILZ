#!/bin/bash
# Post-create script for Azure AI Foundry Development Container
# This script runs after the container is created

set -e

echo "========================================"
echo "Azure AI Foundry Dev Container Setup"
echo "========================================"

# Update pip
echo "📦 Updating pip..."
python -m pip install --upgrade pip

# Install/upgrade Agent Framework
echo "🤖 Installing Microsoft Agent Framework..."
pip install agent-framework-azure-ai --pre --upgrade

# Install development tools
echo "🛠️  Installing development tools..."
pip install \
    black \
    flake8 \
    pylint \
    pytest \
    pytest-cov \
    pytest-asyncio \
    ipython \
    python-dotenv

# Install Azure CLI extensions
echo "☁️  Installing Azure CLI extensions..."
az extension add --name ai-foundry --yes || true
az extension add --name application-insights --yes || true

# Verify installations
echo ""
echo "✅ Verifying installations..."
echo ""

echo "Python version:"
python --version

echo ""
echo "pip packages:"
pip list | grep -E "(agent-framework|azure-)"

echo ""
echo "Azure CLI version:"
az version --output table 2>/dev/null || echo "Azure CLI not configured yet"

echo ""
echo "Foundry Local CLI:"
foundrylocal --version 2>/dev/null || echo "Foundry Local CLI: Simulated version (install actual CLI)"

# Create sample directory structure
echo ""
echo "📁 Creating sample directory structure..."
mkdir -p /workspace/agents
mkdir -p /workspace/tests
mkdir -p /workspace/docs
mkdir -p /workspace/.vscode

# Create a sample .env template if it doesn't exist
if [ ! -f /workspace/.env.example ]; then
    echo "📝 Creating .env.example template..."
    cat > /workspace/.env.example << 'EOF'
# Azure Subscription
AZURE_SUBSCRIPTION_ID=your-subscription-id
AZURE_RESOURCE_GROUP=your-resource-group
AZURE_LOCATION=eastus

# Azure AI Foundry
AZURE_AI_FOUNDRY_ENDPOINT=https://your-foundry.aiservices.azure.com
AZURE_AI_FOUNDRY_API_KEY=your-api-key

# Azure Storage
AZURE_STORAGE_ACCOUNT_NAME=your-storage-account
AZURE_STORAGE_CONNECTION_STRING=your-connection-string

# Azure Cosmos DB
AZURE_COSMOS_ENDPOINT=https://your-cosmos.documents.azure.com
AZURE_COSMOS_KEY=your-cosmos-key
AZURE_COSMOS_DATABASE=your-database
AZURE_COSMOS_CONTAINER=your-container

# Azure Application Insights
AZURE_APP_INSIGHTS_CONNECTION_STRING=your-connection-string
AZURE_APP_INSIGHTS_INSTRUMENTATION_KEY=your-instrumentation-key

# Model Configuration
MODEL_DEPLOYMENT_NAME=gpt-4o
EMBEDDING_DEPLOYMENT_NAME=text-embedding-3-large

# Local Development
FOUNDRY_LOCAL_ENABLED=true
LOCAL_MODEL_NAME=qwen2.5-0.5b
LOG_LEVEL=DEBUG
EOF
fi

# Create setup helper script
echo ""
echo "📝 Creating setup helper script..."
cat > /workspace/setup-env.sh << 'EOF'
#!/bin/bash
# Source this script to set up your development environment
# Usage: source setup-env.sh

if [ -f .env ]; then
    echo "✅ Loading environment variables from .env"
    export $(grep -v '^#' .env | xargs)
    echo "✅ Environment variables loaded"
else
    echo "⚠️  No .env file found. Copy .env.example to .env and configure it."
    echo "   cp .env.example .env"
fi

# Azure CLI login check
if ! az account show &>/dev/null; then
    echo ""
    echo "🔐 Azure CLI not authenticated. Run: az login"
fi

echo ""
echo "🚀 Development environment ready!"
echo ""
echo "Quick Start Commands:"
echo "  • Python agent: python agents/your_agent.py"
echo "  • Run tests: pytest tests/"
echo "  • Format code: black ."
echo "  • Lint code: flake8 ."
echo ""
EOF

chmod +x /workspace/setup-env.sh

# Create sample requirements.txt
if [ ! -f /workspace/requirements.txt ]; then
    echo "📝 Creating requirements.txt..."
    cat > /workspace/requirements.txt << 'EOF'
# Microsoft Agent Framework
agent-framework-azure-ai

# Azure SDKs
azure-identity
azure-keyvault-secrets
azure-storage-blob
azure-cosmos
azure-ai-evaluation
azure-monitor-opentelemetry

# OpenTelemetry
opentelemetry-api
opentelemetry-sdk
opentelemetry-instrumentation

# Development Tools
python-dotenv
pydantic
pyyaml
requests
aiohttp

# Testing
pytest
pytest-cov
pytest-asyncio

# Code Quality
black
flake8
pylint

# Jupyter
ipython
ipykernel
jupyter
jupyterlab
EOF
fi

# Create sample pytest configuration
if [ ! -f /workspace/pytest.ini ]; then
    echo "📝 Creating pytest.ini..."
    cat > /workspace/pytest.ini << 'EOF'
[pytest]
testpaths = tests
python_files = test_*.py
python_classes = Test*
python_functions = test_*
addopts = 
    -v
    --strict-markers
    --cov=agents
    --cov-report=term-missing
    --cov-report=html
markers =
    unit: Unit tests
    integration: Integration tests
    slow: Slow tests
EOF
fi

# Create sample .gitignore
if [ ! -f /workspace/.gitignore ]; then
    echo "📝 Creating .gitignore..."
    cat > /workspace/.gitignore << 'EOF'
# Environment
.env
.env.local
*.env

# Python
__pycache__/
*.py[cod]
*$py.class
*.so
.Python
env/
venv/
.venv/
ENV/
build/
develop-eggs/
dist/
downloads/
eggs/
.eggs/
lib/
lib64/
parts/
sdist/
var/
wheels/
*.egg-info/
.installed.cfg
*.egg

# Testing
.pytest_cache/
.coverage
htmlcov/
.tox/

# IDE
.vscode/
.idea/
*.swp
*.swo
*~

# Foundry Local
.foundry/
models/

# Azure
.azure/

# OS
.DS_Store
Thumbs.db

# Logs
*.log
logs/
EOF
fi

echo ""
echo "========================================"
echo "✅ Setup Complete!"
echo "========================================"
echo ""
echo "Next Steps:"
echo "1. Copy .env.example to .env and configure your Azure resources"
echo "2. Run 'source setup-env.sh' to load environment variables"
echo "3. Authenticate with Azure: az login"
echo "4. Start building agents in the 'agents' directory"
echo ""
echo "Documentation:"
echo "• Foundry Local Setup: docs/local-development/foundry-local-setup.md"
echo "• VS Code Setup: docs/local-development/vscode-setup.md"
echo "• Sample Agents: samples/"
echo ""
