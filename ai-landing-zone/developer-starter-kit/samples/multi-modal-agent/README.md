# Multi-Modal Agent Sample

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Setup Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

## 📚 Glossary of Terms

Before diving in, here are key technical terms you'll encounter:

- **Multi-Modal AI**: AI models that can process and understand multiple types of input (text, images, audio) simultaneously, enabling richer analysis and insights.
- **Vision Model**: AI models like GPT-4o and GPT-5.1 that can "see" and understand images, diagrams, charts, and visual content.
- **Base64 Encoding**: A method to convert images into text format so they can be sent to AI models via API calls.
- **OCR (Optical Character Recognition)**: Technology that extracts text from images and scanned documents.
- **Architecture Diagram**: Visual representation of system components, their relationships, and data flows in technical infrastructure.
- **Embedding**: Numerical representation of content (text or images) used for similarity comparison and semantic search.
- **Token**: Unit of text or image content that AI models process and charge for (roughly 1 token ≈ 4 characters for text, varies for images).
- **Security Review**: Systematic examination of architecture diagrams to identify potential security vulnerabilities and compliance issues.

## Table of Contents

- [What is the Multi-Modal Agent?](#what-is-the-multi-modal-agent)
- [Features](#features)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Project Structure](#project-structure)
- [Configuration](#configuration)
- [Model Selection Guide](#model-selection-guide)
- [Usage Examples](#usage-examples)
- [How It Works](#how-it-works)
- [Advanced Use Cases](#advanced-use-cases)
- [Testing](#testing)
- [Deployment](#deployment)
- [Troubleshooting](#troubleshooting)
- [Next Steps](#next-steps)

## What is the Multi-Modal Agent?

The Multi-Modal Agent is an AI-powered assistant that can analyze and understand both **text and visual content** using Azure OpenAI's advanced vision models (GPT-4o, GPT-5.1). Unlike traditional text-only agents, this agent can "see" and interpret images, making it perfect for:

- **Architecture Review**: Analyze cloud infrastructure diagrams and provide security recommendations
- **Document Processing**: Extract text and data from scanned invoices, contracts, and forms
- **Chart Analysis**: Interpret graphs, charts, and data visualizations
- **Code Review**: Analyze code screenshots and provide feedback
- **Image Comparison**: Compare multiple images side-by-side for differences

**In Simple Terms:** Think of this agent as having both reading skills (text processing) and vision (image understanding). Just like you can look at an architecture diagram and understand the components, data flows, and potential issues, this AI agent can do the same—but faster and with comprehensive analysis.

## Features

### 🖼️ **Image Analysis**

- General image understanding and description
- Object detection and classification
- Scene understanding and context extraction
- Image quality assessment

### 🏗️ **Architecture Diagram Review**

- Component identification (VMs, databases, networks, load balancers)
- Data flow analysis and mapping
- Security vulnerability detection
- **Automated security review** using Microsoft security frameworks
- Cost optimization recommendations
- Compliance checking (CAF, WAF guidelines)

### 📄 **Document OCR**

- Text extraction from scanned documents
- Layout preservation and formatting detection
- Multi-language support
- Table and form extraction

### 📊 **Chart and Graph Analysis**

- Chart type identification (bar, line, pie, scatter)
- Data value extraction
- Trend analysis and insights
- Anomaly detection

### 🔍 **Image Comparison**

- Side-by-side image comparison
- Difference highlighting
- Change detection
- Before/after analysis

## Prerequisites

### Required Azure Resources

1. **Azure AI Foundry Project** - Your AI development workspace

   - Get from: [Azure AI Foundry Portal](https://ai.azure.com)
   - Copy the endpoint URL from Settings → Deployments

2. **GPT-4o or GPT-5.1 Model Deployment** - Vision-enabled AI model

   - Deploy via AI Foundry: Models → Deploy → Select gpt-4o or gpt-5.1
   - Ensure vision capabilities are enabled
   - Note the deployment name (e.g., "gpt-5.1")

3. **Azure Storage Account** (Optional) - For storing processed images
   - Create via: Azure Portal → Storage Accounts → Create
   - Enable: Blob Storage, Hierarchical Namespace (ADLS Gen2)

### Required Software

- **Python 3.11+** - [Download](https://www.python.org/downloads/)
- **Azure CLI** - For authentication ([Install Guide](https://docs.microsoft.com/cli/azure/install-azure-cli))
- **Git** - For cloning the repository

### Authentication Setup

```bash
# Login to Azure (required for Managed Identity authentication)
az login

# Set your subscription (if you have multiple)
az account set --subscription "Your Subscription Name"
```

## Quick Start

Get up and running in **15 minutes**:

### 1. Install Dependencies

```bash
# Navigate to multi-modal-agent directory
cd ai-landing-zone/developer-starter-kit/samples/multi-modal-agent

# Install Python packages
pip install -r requirements.txt
```

### 2. Configure Environment

```bash
# Copy environment template
cp .env.example .env

# Edit .env with your Azure settings
# AZURE_AI_FOUNDRY_ENDPOINT=https://your-project.api.azureml.ms
# AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5.1
```

### 3. Run the Agent

```bash
# Start interactive mode
python agent.py

# Example interaction:
> analyze examples/azure_architecture.png
✅ Analyzing image with vision model...
📊 Analysis complete!

Architecture Type: 3-tier web application
Components Identified: 8
Security Issues: 2 medium-severity findings
Cost Estimate: $8,500/month
```

### 4. Try Different Tools

```bash
# Analyze an architecture diagram
> analyze-diagram examples/azure_architecture.png

# Extract text from a scanned document
> ocr examples/scanned_invoice.png

# Analyze a chart
> analyze-chart examples/performance_graph.png

# Compare two images
> compare-images examples/before.png examples/after.png
```

## Project Structure

```
multi-modal-agent/
├── agent.py                    # Main agent implementation (300+ lines)
├── config.py                   # Configuration management (100+ lines)
├── requirements.txt            # Python dependencies
├── .env.example                # Environment variable template
├── README.md                   # This file
│
├── tools/                      # Vision analysis tools
│   ├── __init__.py             # Package initialization
│   ├── image_analysis_tool.py  # General image analysis (150+ lines)
│   ├── diagram_analysis_tool.py # Architecture diagram review with security (250+ lines)
│   ├── ocr_tool.py             # Document text extraction (180+ lines)
│   ├── chart_analysis_tool.py  # Graph and chart interpretation (200+ lines)
│   └── compare_images_tool.py  # Side-by-side comparison (150+ lines)
│
├── tests/                      # Unit tests
│   ├── conftest.py             # Test fixtures
│   ├── test_image_analysis.py  # Image analysis tests
│   ├── test_diagram_analysis.py # Diagram analysis tests
│   ├── test_ocr.py             # OCR tests
│   ├── test_chart_analysis.py  # Chart analysis tests
│   └── test_compare_images.py  # Comparison tests
│
└── examples/                   # Sample images
    ├── README.md               # Example file documentation
    ├── azure_architecture.png  # Sample Azure diagram
    ├── scanned_invoice.png     # Sample invoice image
    ├── performance_graph.png   # Sample chart/graph
    └── code_screenshot.png     # Sample code image
```

## Configuration

The agent uses environment variables for configuration. Create a `.env` file:

```bash
# ====================
# REQUIRED SETTINGS
# ====================

# Azure AI Foundry
AZURE_AI_FOUNDRY_ENDPOINT=https://your-foundry-project.api.azureml.ms
AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5.1  # or gpt-4o

# ====================
# OPTIONAL SETTINGS
# ====================

# Azure Storage (for saving processed images)
AZURE_STORAGE_ACCOUNT_URL=
AZURE_STORAGE_CONTAINER_NAME=processed-images

# Application Insights (for telemetry)
AZURE_APP_INSIGHTS_CONNECTION_STRING=

# Model Configuration
MAX_IMAGE_SIZE_MB=20             # Maximum image size
ALLOWED_IMAGE_FORMATS=png,jpg,jpeg,gif,bmp,tiff
VISION_MODEL_TEMPERATURE=0.3     # Lower = more consistent, Higher = more creative

# Security Review Settings
ENABLE_SECURITY_REVIEW=true      # Enable automated security analysis
SECURITY_FRAMEWORKS=CAF,WAF,CIS  # Frameworks to check against
```

### Environment Variable Details

| Variable                               | Required | Default | Description                          |
| -------------------------------------- | -------- | ------- | ------------------------------------ |
| `AZURE_AI_FOUNDRY_ENDPOINT`            | ✅ Yes   | None    | Azure AI Foundry project endpoint    |
| `AZURE_AI_FOUNDRY_DEPLOYMENT`          | ✅ Yes   | gpt-5.1 | Vision model deployment name         |
| `AZURE_STORAGE_ACCOUNT_URL`            | ❌ No    | None    | Storage account for processed images |
| `AZURE_APP_INSIGHTS_CONNECTION_STRING` | ❌ No    | None    | Application Insights for monitoring  |
| `MAX_IMAGE_SIZE_MB`                    | ❌ No    | 20      | Maximum allowed image size           |
| `VISION_MODEL_TEMPERATURE`             | ❌ No    | 0.3     | Model creativity level (0.0-1.0)     |
| `ENABLE_SECURITY_REVIEW`               | ❌ No    | true    | Enable automated security analysis   |

**Authentication:** This agent uses `DefaultAzureCredential` which automatically tries:

1. **Environment variables** (AZURE_CLIENT_ID, AZURE_TENANT_ID, AZURE_CLIENT_SECRET)
2. **Managed Identity** (when deployed to Azure)
3. **Azure CLI** (az login)
4. **Visual Studio Code** (Azure Account extension)

For local development, simply run `az login`.

## Model Selection Guide

### GPT-5.1 Series (Recommended for Production)

**Best for:** Production applications requiring highest accuracy and large context

| Model           | Context Window | Capabilities                 | Cost (per 1M tokens) | When to Use                                     |
| --------------- | -------------- | ---------------------------- | -------------------- | ----------------------------------------------- |
| `gpt-5.1`       | 400K tokens    | Best reasoning, vision, code | $5.00                | Complex architecture reviews, detailed analysis |
| `gpt-5.1-chat`  | 128K tokens    | Conversational + vision      | $3.00                | Interactive image analysis sessions             |
| `gpt-5.1-codex` | 128K tokens    | Code-specialized + vision    | $4.00                | Code screenshot analysis                        |

### GPT-4o Series (Cost-Effective)

**Best for:** Cost-sensitive applications with good accuracy

| Model         | Context Window | Capabilities           | Cost (per 1M tokens) | When to Use                     |
| ------------- | -------------- | ---------------------- | -------------------- | ------------------------------- |
| `gpt-4o`      | 128K tokens    | Vision + text          | $2.50                | General image analysis, OCR     |
| `gpt-4o-mini` | 128K tokens    | Faster, cheaper vision | $0.15                | High-volume document processing |

### o-Series (Reasoning Focus)

**Best for:** Complex analysis requiring step-by-step reasoning

| Model     | Context Window | Capabilities                        | Cost (per 1M tokens) | When to Use                           |
| --------- | -------------- | ----------------------------------- | -------------------- | ------------------------------------- |
| `o3`      | 200K tokens    | Advanced reasoning + vision         | $15.00               | Security reviews, compliance checking |
| `o3-mini` | 128K tokens    | Reasoning + vision (cost-effective) | $1.20                | Architecture validation               |

### Third-Party Models (Via Azure AI Foundry)

**Alternative options** for specific use cases:

- **DeepSeek V3.1** - Specialized document AI, excellent for invoice/contract extraction
- **Llama 4 Maverick** - Open-source, cost-effective for basic image analysis
- **Mistral Document AI** - Optimized for document understanding and OCR

### Model Selection Decision Tree

```
┌─ Need highest accuracy + security review?
│  └─ Use: gpt-5.1 or o3
│
├─ Processing high volume of images?
│  └─ Use: gpt-4o-mini (cost-effective)
│
├─ Interactive conversation with images?
│  └─ Use: gpt-5.1-chat or gpt-4o
│
├─ Analyzing code screenshots?
│  └─ Use: gpt-5.1-codex
│
└─ Budget-constrained development/testing?
   └─ Use: gpt-4o-mini or Llama 4 Maverick
```

## Usage Examples

### Example 1: Analyze Architecture Diagram

```python
# Start the agent
python agent.py

# Analyze Azure architecture diagram
> analyze-diagram examples/azure_architecture.png

# Output:
✅ Architecture Analysis Complete

📋 Diagram Type: 3-tier web application with AI services
🏗️ Components Identified (12):
   - Azure Application Gateway (Web tier entry point)
   - 2x Web VMs (Standard_D4s_v3)
   - Azure Load Balancer (Internal)
   - 2x API VMs (Standard_E4s_v3)
   - Azure AI Foundry (GPT-5.1 deployment)
   - Azure AI Search (Semantic search)
   - Cosmos DB (NoSQL database, 400 RU/s)
   - Azure Storage Account (ADLS Gen2)
   - Azure Key Vault (Secrets management)
   - Application Insights (Monitoring)
   - Private Endpoints (Network isolation)

🔐 Security Review (2 findings):
   ⚠️ MEDIUM: NSG rules should restrict API tier to Web subnet only
   ⚠️ MEDIUM: Consider enabling Azure DDoS Protection Standard

💰 Cost Estimate: $8,500/month
   - Compute (VMs): $2,400
   - AI Services: $3,000
   - Data Services: $1,600
   - Networking: $600
   - Monitoring: $300
   - Other: $600

📊 Recommendations (5):
   ✅ Use Azure Reserved Instances for VMs (save 30-50%)
   ✅ Enable autoscale to reduce idle capacity
   ✅ Implement geo-redundant storage for disaster recovery
   ✅ Add Azure Front Door for global load balancing
   ✅ Enable diagnostic settings for compliance auditing
```

### Example 2: Extract Text from Scanned Invoice

```python
> ocr examples/scanned_invoice.png

# Output:
✅ OCR Extraction Complete

📄 Text Extracted (95% confidence):
---
INVOICE

Acme Corporation
123 Business Street
Seattle, WA 98101

BILL TO: Contoso Ltd.
456 Enterprise Avenue
Redmond, WA 98052

Invoice Number: INV-2024-001234
Invoice Date: November 15, 2024
Due Date: December 15, 2024

Item                    Qty    Rate        Amount
---------------------------------------------------
Azure AI Consulting     40     $200.00     $8,000.00
Cloud Architecture      20     $250.00     $5,000.00
Developer Training      24     $150.00     $3,600.00

                       Subtotal:  $16,600.00
                     Tax (10%):   $1,660.00
                          TOTAL:  $18,260.00
---

📊 Structured Data Extracted:
{
  "invoice_number": "INV-2024-001234",
  "invoice_date": "2024-11-15",
  "due_date": "2024-12-15",
  "vendor": "Acme Corporation",
  "customer": "Contoso Ltd.",
  "subtotal": 16600.00,
  "tax": 1660.00,
  "total": 18260.00,
  "line_items": [
    {"description": "Azure AI Consulting", "qty": 40, "rate": 200, "amount": 8000},
    {"description": "Cloud Architecture", "qty": 20, "rate": 250, "amount": 5000},
    {"description": "Developer Training", "qty": 24, "rate": 150, "amount": 3600}
  ]
}
```

### Example 3: Analyze Performance Chart

```python
> analyze-chart examples/performance_graph.png

# Output:
✅ Chart Analysis Complete

📊 Chart Type: Line graph (time series)
📈 Title: "API Response Time - Last 7 Days"

📉 Data Insights:
   - Metric: Response time (milliseconds)
   - Time Period: Nov 24 - Nov 30, 2024
   - Data Points: 168 (hourly measurements)

   Average Response Time: 145 ms
   Minimum: 95 ms (Nov 26, 3 AM)
   Maximum: 420 ms (Nov 28, 2 PM)

   Trend: ⚠️ Increasing over time (10% degradation)

🔍 Anomalies Detected (2):
   ⚠️ Nov 28, 2 PM: Spike to 420 ms (190% above baseline)
   ⚠️ Nov 29, 9 AM: Sustained high latency (250+ ms for 3 hours)

💡 Recommendations:
   - Investigate Nov 28 spike (possible deployment or traffic surge)
   - Review Nov 29 sustained latency (database query performance?)
   - Consider adding auto-scaling rules for peak traffic
   - Set up alerts for response times > 200 ms
```

### Example 4: Compare Two Images

```python
> compare-images examples/before_deployment.png examples/after_deployment.png

# Output:
✅ Image Comparison Complete

🔍 Differences Found: 8 changes

📋 Structural Changes:
   ✅ Added: Azure Front Door (global load balancing)
   ✅ Added: Azure DDoS Protection Standard
   ✅ Added: 2 additional regions (East US 2, West Europe)
   ✅ Removed: Single-region deployment

🔐 Security Improvements:
   ✅ Added: Private Endpoints for all data services
   ✅ Added: Network Security Groups on all subnets
   ✅ Added: Azure Key Vault for secrets management

💰 Cost Impact: +$3,200/month (38% increase)
   - Multi-region deployment: +$2,400
   - DDoS Protection: +$500
   - Front Door: +$300

📊 Improvements:
   ✅ High Availability: 99.99% SLA (was 99.9%)
   ✅ Global Reach: 3 regions (was 1)
   ✅ Security Posture: +45% (8 new controls)
   ✅ Disaster Recovery: RPO < 1 hour (was 4 hours)
```

## How It Works

### Vision Model Processing

The agent uses Azure OpenAI's vision models (GPT-4o/GPT-5.1) which can process images alongside text. Here's how:

#### 1. Image Encoding

Images are converted to base64 format for API transmission:

```python
import base64

def encode_image(image_path: str) -> str:
    """Encode image to base64 for vision model."""
    with open(image_path, "rb") as image_file:
        return base64.b64encode(image_file.read()).decode('utf-8')
```

#### 2. Vision API Call

The agent sends both text prompts and encoded images:

```python
messages = [
    {
        "role": "user",
        "content": [
            {"type": "text", "text": "Analyze this architecture diagram"},
            {
                "type": "image_url",
                "image_url": {"url": f"data:image/png;base64,{encoded_image}"}
            }
        ]
    }
]

response = ai_client.inference.chat.completions.create(
    model="gpt-5.1",
    messages=messages,
    temperature=0.3
)
```

#### 3. Response Processing

The vision model returns structured analysis:

```json
{
  "diagram_type": "3-tier web application",
  "components": [
    { "name": "Azure App Gateway", "type": "load_balancer", "tier": "web" },
    { "name": "Web VMs", "type": "compute", "count": 2 }
  ],
  "data_flows": [
    { "from": "Internet", "to": "App Gateway", "protocol": "HTTPS" }
  ],
  "security_findings": [
    { "severity": "medium", "issue": "NSG rules too permissive" }
  ]
}
```

### Architecture Diagram Security Review

The `DiagramAnalysisTool` performs automated security review using Microsoft security frameworks:

```python
# Security review frameworks
frameworks = {
    "CAF": "Cloud Adoption Framework",
    "WAF": "Well-Architected Framework",
    "CIS": "CIS Azure Foundations Benchmark",
    "NIST": "NIST Cybersecurity Framework"
}

# Security checks performed
security_checks = [
    "Network isolation (private endpoints, NSGs)",
    "Identity and access (managed identities, RBAC)",
    "Data protection (encryption at rest/in transit)",
    "Monitoring and logging (diagnostic settings)",
    "Compliance (policy assignments, regulatory requirements)"
]
```

The tool generates a comprehensive security report with:

- Severity-rated findings (Critical, High, Medium, Low)
- Specific remediation steps
- Compliance mapping to frameworks
- Cost impact of security improvements

### OCR Text Extraction

The OCR tool uses vision models optimized for text extraction:

```python
# OCR-optimized prompt
ocr_prompt = """Extract all visible text from this image.
Preserve formatting, layout, and structure.
Include tables, forms, and handwritten text if present.
Indicate confidence levels for extracted text."""

# Vision model with high detail
response = ai_client.inference.chat.completions.create(
    model="gpt-5.1",
    messages=[{"role": "user", "content": [text_prompt, image]}],
    temperature=0.1,  # Low temperature for consistent extraction
    max_tokens=4000   # Allow long text extraction
)
```

## Advanced Use Cases

### 1. Automated Architecture Documentation

Generate documentation from diagrams:

```python
from tools.diagram_analysis_tool import DiagramAnalysisTool

tool = DiagramAnalysisTool(config, credential)

# Analyze diagram
analysis = await tool.execute(
    "architecture_v2.png",
    include_security_review=True,
    include_cost_estimate=True,
    output_format="markdown"
)

# Generates:
# - Component inventory
# - Data flow diagrams (mermaid)
# - Security review report
# - Cost breakdown
# - Deployment recommendations
```

### 2. Invoice Processing Pipeline

Batch process scanned invoices:

```python
from tools.ocr_tool import OCRTool

tool = OCRTool(config, credential)

# Process batch of invoices
invoices = ["invoice1.png", "invoice2.png", "invoice3.png"]

for invoice_path in invoices:
    result = await tool.execute(
        invoice_path,
        extract_structured_data=True,
        output_format="json"
    )

    # Save to database
    db.insert("invoices", result["structured_data"])
```

### 3. Performance Monitoring Dashboard

Analyze charts from monitoring dashboards:

```python
from tools.chart_analysis_tool import ChartAnalysisTool

tool = ChartAnalysisTool(config, credential)

# Analyze performance chart
analysis = await tool.execute(
    "performance_dashboard.png",
    detect_anomalies=True,
    calculate_trends=True
)

# Alert on anomalies
if analysis["anomalies"]:
    send_alert(f"Performance anomaly detected: {analysis['anomalies']}")
```

### 4. Code Review from Screenshots

Review code screenshots (Slack, Teams, email):

```python
from tools.image_analysis_tool import ImageAnalysisTool

tool = ImageAnalysisTool(config, credential)

# Analyze code screenshot
review = await tool.execute(
    "code_snippet.png",
    analysis_type="code_review",
    custom_prompt="""Review this code for:
    1. Security vulnerabilities
    2. Performance issues
    3. Best practices violations
    4. Suggested improvements"""
)
```

### 5. Infrastructure Change Detection

Compare architecture diagrams before/after changes:

```python
from tools.compare_images_tool import CompareImagesTool

tool = CompareImagesTool(config, credential)

# Compare diagrams
comparison = await tool.execute(
    "architecture_before.png",
    "architecture_after.png",
    analysis_type="infrastructure_changes"
)

# Generate change report
report = {
    "added_components": comparison["additions"],
    "removed_components": comparison["removals"],
    "security_impact": comparison["security_delta"],
    "cost_impact": comparison["cost_delta"]
}
```

## Testing

### Run Unit Tests

```bash
# Install test dependencies
pip install pytest pytest-asyncio pytest-mock

# Run all tests
pytest tests/ -v

# Run specific test file
pytest tests/test_diagram_analysis.py -v

# Run with coverage
pytest tests/ --cov=tools --cov-report=html
```

### Test Coverage

The test suite covers:

✅ **Image Analysis Tool** (test_image_analysis.py)

- General image understanding
- Object detection
- Scene analysis
- Error handling

✅ **Diagram Analysis Tool** (test_diagram_analysis.py)

- Component identification
- Security review execution
- Cost estimation
- Framework compliance checking

✅ **OCR Tool** (test_ocr.py)

- Text extraction accuracy
- Layout preservation
- Structured data extraction
- Multi-language support

✅ **Chart Analysis Tool** (test_chart_analysis.py)

- Chart type detection
- Data value extraction
- Trend analysis
- Anomaly detection

✅ **Compare Images Tool** (test_compare_images.py)

- Difference detection
- Change categorization
- Impact assessment

### Sample Test

```python
@pytest.mark.asyncio
async def test_diagram_security_review(mock_config, mock_credential):
    """Test security review of architecture diagram."""
    tool = DiagramAnalysisTool(mock_config, mock_credential)

    result = await tool.execute(
        "test_architecture.png",
        include_security_review=True
    )

    assert "security_findings" in result
    assert len(result["security_findings"]) > 0
    assert all(f["severity"] in ["critical", "high", "medium", "low"]
               for f in result["security_findings"])
```

## Deployment

### Option 1: Docker Container

```bash
# Build Docker image
docker build -t multi-modal-agent .

# Run container
docker run -d \
  --name multi-modal-agent \
  -e AZURE_AI_FOUNDRY_ENDPOINT=https://your-project.api.azureml.ms \
  -e AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5.1 \
  -p 8000:8000 \
  multi-modal-agent
```

### Option 2: Azure Container Apps

```bash
# Create Container App
az containerapp create \
  --name multi-modal-agent \
  --resource-group your-rg \
  --environment your-env \
  --image your-acr.azurecr.io/multi-modal-agent:latest \
  --target-port 8000 \
  --ingress external \
  --env-vars \
    AZURE_AI_FOUNDRY_ENDPOINT=https://your-project.api.azureml.ms \
    AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5.1 \
  --system-assigned
```

### Option 3: Azure Functions

Deploy as serverless function for on-demand image analysis.

## Troubleshooting

### Issue 1: "Image too large" Error

**Problem:** Image exceeds size limit (default 20 MB)

**Solution:**

```bash
# Option 1: Increase limit in .env
MAX_IMAGE_SIZE_MB=50

# Option 2: Resize image before uploading
from PIL import Image
img = Image.open("large_image.png")
img.thumbnail((2000, 2000))  # Resize to max 2000x2000
img.save("resized_image.png")
```

### Issue 2: Poor OCR Accuracy

**Problem:** Text extraction has low confidence or errors

**Solutions:**

- Ensure image is high resolution (minimum 150 DPI)
- Pre-process image to improve contrast
- Use GPT-5.1 instead of GPT-4o for better accuracy
- Split multi-page documents into separate images

```python
# Improve image contrast before OCR
from PIL import Image, ImageEnhance

img = Image.open("scanned_doc.png")
enhancer = ImageEnhance.Contrast(img)
enhanced = enhancer.enhance(2.0)  # Increase contrast by 2x
enhanced.save("enhanced_doc.png")
```

### Issue 3: Security Review Not Finding Issues

**Problem:** Diagram analysis doesn't report security findings

**Solution:**

```bash
# Ensure security review is enabled
ENABLE_SECURITY_REVIEW=true

# Add more frameworks to check
SECURITY_FRAMEWORKS=CAF,WAF,CIS,NIST

# Use GPT-5.1 or o3 for better analysis
AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5.1
```

### Issue 4: Authentication Errors

**Problem:** "Unable to authenticate" or "Credential error"

**Solution:**

```bash
# Verify Azure CLI login
az login
az account show

# Check subscription is correct
az account set --subscription "Your Subscription"

# Verify AI Foundry endpoint
az ml workspace show --name your-workspace --resource-group your-rg
```

## Next Steps

### Learn More

- **[Multi-Modal AI Guide](../docs/MULTI_MODAL.md)** - Deep dive into vision models
- **[Security Review Guide](../docs/SECURITY_REVIEW.md)** - Security analysis best practices
- **[Prompt Optimization](../docs/PROMPT_OPTIMIZATION.md)** - Improve vision model accuracy

### Enhancement Ideas

1. **Video Frame Analysis** - Extract and analyze frames from videos
2. **Batch Processing** - Process multiple images in parallel
3. **Custom Security Rules** - Define organization-specific security checks
4. **Integration with Azure Policy** - Auto-remediate security findings
5. **Multi-Language OCR** - Support for 50+ languages
6. **Handwriting Recognition** - Analyze handwritten notes and forms

### Related Samples

- **[File Upload Agent](../file-upload-agent/)** - Upload and store images for analysis
- **[Agent Evaluation Framework](../agent-evaluation/)** - Evaluate vision model accuracy
- **[Multi-Agent Orchestration](../multi-agent-orchestration/)** - Coordinate multiple vision agents

---

**Questions or Issues?** Open an issue in the repository or contact the Azure AI Foundry team.
