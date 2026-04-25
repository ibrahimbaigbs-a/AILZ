# File Upload Agent - Azure Blob Storage Integration

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Setup Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

## Overview

**What is This Project?**  
This agent handles file uploads to Azure Blob Storage and processes them using AI. Think of it as a smart file manager that can upload documents, analyze their contents with vision AI, index them for search, and extract key information automatically.

**Real-World Use Case:**  
A company receives hundreds of invoices, contracts, and reports daily. Instead of manually reviewing each file:

1. Upload files → Agent stores them in Azure Blob Storage
2. AI analyzes → Extracts text, identifies document type, detects key information
3. Indexing → Makes files searchable in Azure AI Search
4. Retrieval → Users can ask "Show me all invoices from November 2025"

**What Will This Agent Do?**

- 📤 Upload files to Azure Blob Storage (PDFs, images, Word docs, Excel)
- 🔍 Analyze files with multi-modal AI (read text from images, understand diagrams)
- 📊 Extract structured data (invoice totals, dates, vendor names)
- 🔎 Index files in Azure AI Search for semantic search
- 📥 Download and retrieve files on demand
- 🗂️ Organize files by type (invoices, contracts, reports)

**Perfect For:**

- ✅ Document management systems
- ✅ Invoice processing automation
- ✅ Contract analysis and extraction
- ✅ Archival and compliance systems
- ✅ Learning file handling patterns with AI

**📚 Glossary:**

- **Azure Blob Storage** - Cloud storage for files (like Dropbox/Google Drive but for apps)
- **Multi-Modal AI** - AI that can understand both text and images
- **OCR (Optical Character Recognition)** - Reading text from images/scans
- **Semantic Search** - Search by meaning, not just keywords (e.g., "urgent invoices" finds invoices with "ASAP", "expedite")
- **Indexing** - Making files searchable by extracting and storing their content
- **Metadata** - Information about a file (size, type, upload date, tags)
- **SAS Token** - Temporary secure password for accessing Azure Storage
- **Content Type** - File format (PDF, JPEG, DOCX, etc.)

---

## Table of Contents

1. [Features](#features)
2. [Prerequisites](#prerequisites)
3. [Quick Start](#quick-start)
4. [Project Structure](#project-structure)
5. [Configuration](#configuration)
6. [Usage Examples](#usage-examples)
7. [How It Works](#how-it-works)
8. [Testing](#testing)
9. [Deployment](#deployment)
10. [Troubleshooting](#troubleshooting)
11. [Next Steps](#next-steps)

---

## Features

### File Upload & Storage

- ✅ Upload files to Azure Blob Storage with managed identity (no keys needed)
- ✅ Support multiple file types: PDF, DOCX, XLSX, JPEG, PNG, TXT
- ✅ Automatic content type detection
- ✅ File size validation (configurable limits)
- ✅ Progress tracking for large uploads

### AI-Powered File Analysis

- ✅ Multi-modal analysis (text + vision) using GPT-5.1 or GPT-4o
- ✅ OCR for scanned documents and images
- ✅ Document classification (invoice, contract, report, etc.)
- ✅ Key information extraction (dates, amounts, entities)
- ✅ Architecture diagram understanding

### Search & Retrieval

- ✅ Automatic indexing to Azure AI Search
- ✅ Semantic search capabilities
- ✅ Metadata-based filtering
- ✅ Download files by name or query
- ✅ List files with filters

### Error Handling & Reliability

- ✅ Retry logic for failed uploads (exponential backoff)
- ✅ Validation before upload (file size, type, existence)
- ✅ Graceful error messages
- ✅ Application Insights telemetry

---

## Prerequisites

**Required Azure Resources:**

| Resource              | Purpose                             | Configuration                   |
| --------------------- | ----------------------------------- | ------------------------------- |
| Azure Storage Account | Store uploaded files                | HNS enabled, managed identity   |
| Azure AI Foundry      | Multi-modal AI analysis             | GPT-4o or GPT-5.1 deployment    |
| Azure AI Search       | Index files for semantic search     | Basic tier or higher            |
| Application Insights  | Telemetry and monitoring (optional) | Auto-configured with AI Foundry |

**Required Software:**

| Software          | Minimum Version | Installation Guide                                                 |
| ----------------- | --------------- | ------------------------------------------------------------------ |
| Python            | 3.11+           | [Download](https://www.python.org/downloads/)                      |
| Azure CLI         | 2.50+           | [Setup Guide](../../docs/local-development/azure-cli-guide.md)     |
| Foundry Local CLI | Latest          | [Setup Guide](../../docs/local-development/foundry-local-setup.md) |

---

## Quick Start

**⏱️ Time: 10 minutes**

### Step 1: Navigate to Project Directory 📁

```bash
cd ai-landing-zone/developer-starter-kit/samples/file-upload-agent
```

### Step 2: Install Dependencies 📦

```bash
pip install -r requirements.txt
```

**✅ Success Check:** No errors during installation

### Step 3: Configure Environment Variables 🔧

Copy the example environment file:

```bash
cp .env.example .env
```

Edit `.env` with your Azure resource details:

```env
# Azure Storage Configuration
AZURE_STORAGE_ACCOUNT_URL=https://your-storage.blob.core.windows.net
AZURE_STORAGE_CONTAINER_NAME=documents

# Azure AI Foundry Configuration
AZURE_AI_FOUNDRY_ENDPOINT=https://your-foundry.services.ai.azure.com
AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5.1

# Azure AI Search Configuration (optional)
AZURE_SEARCH_ENDPOINT=https://your-search.search.windows.net
AZURE_SEARCH_INDEX_NAME=documents-index

# Application Insights (optional)
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=...
```

> **💡 Tip:** Use Azure CLI to get your resource URLs:
>
> ```bash
> az storage account show --name <storage-account> --query "primaryEndpoints.blob" -o tsv
> ```

### Step 4: Run the Agent 🚀

```bash
python agent.py
```

**Example Interaction:**

```
You: upload invoice.pdf
Agent: ✅ Uploaded invoice.pdf to Azure Blob Storage
       📄 File size: 245 KB
       🔍 Analyzing with AI...
       📊 Detected: Invoice from Contoso Ltd
       💰 Total amount: $1,245.67
       📅 Invoice date: 2025-11-15
       ✅ Indexed in Azure AI Search

You: search for invoices over $1000
Agent: Found 3 matching files:
       1. invoice.pdf ($1,245.67) - Contoso Ltd
       2. invoice_acme.pdf ($2,350.00) - Acme Corp
       3. Q4_billing.pdf ($5,678.90) - TechStart Inc

You: download invoice.pdf
Agent: ✅ Downloaded invoice.pdf to ./downloads/
```

---

## Project Structure

```
file-upload-agent/
├── agent.py                    # Main agent implementation
├── config.py                   # Configuration management
├── requirements.txt            # Python dependencies
├── .env.example               # Environment variables template
├── README.md                  # This file
│
├── tools/                     # Agent tools
│   ├── __init__.py
│   ├── upload_tool.py         # Azure Blob Storage upload
│   ├── download_tool.py       # File download
│   ├── analyze_tool.py        # Multi-modal AI analysis
│   ├── search_tool.py         # Azure AI Search integration
│   └── list_tool.py           # List files with filters
│
├── tests/                     # Unit tests
│   ├── __init__.py
│   ├── test_upload.py         # Upload tool tests
│   ├── test_analyze.py        # Analysis tests
│   └── test_search.py         # Search tests
│
├── examples/                  # Sample files for testing
│   ├── sample_invoice.pdf
│   ├── sample_contract.docx
│   └── architecture_diagram.png
│
└── downloads/                 # Downloaded files (gitignored)
```

---

## Configuration

### Environment Variables

**Required:**

- `AZURE_STORAGE_ACCOUNT_URL` - Your storage account blob endpoint
- `AZURE_STORAGE_CONTAINER_NAME` - Container name for files (e.g., "documents")
- `AZURE_AI_FOUNDRY_ENDPOINT` - AI Foundry instance endpoint
- `AZURE_AI_FOUNDRY_DEPLOYMENT` - Model deployment name (gpt-5.1 or gpt-4o)

**Optional:**

- `AZURE_SEARCH_ENDPOINT` - AI Search endpoint (enables semantic search)
- `AZURE_SEARCH_INDEX_NAME` - Search index name (default: "documents-index")
- `APPLICATIONINSIGHTS_CONNECTION_STRING` - Telemetry connection string
- `MAX_FILE_SIZE_MB` - Maximum upload size (default: 100 MB)
- `ALLOWED_FILE_TYPES` - Comma-separated file extensions (default: "pdf,docx,xlsx,jpg,png,txt")

### Authentication

This agent uses **Azure Managed Identity** for authentication (recommended for production):

```python
from azure.identity import DefaultAzureCredential

credential = DefaultAzureCredential()
```

**💡 Behind the scenes:** `DefaultAzureCredential` automatically tries multiple authentication methods:

1. Environment variables (for local dev)
2. Managed Identity (for Azure deployment)
3. Azure CLI credentials (for local testing)
4. Visual Studio Code credentials

---

## Usage Examples

### Example 1: Upload a PDF Invoice

```python
from agent import FileUploadAgent

agent = FileUploadAgent()

# Upload file
result = agent.upload_file("invoice_nov_2025.pdf")

print(f"File URL: {result['url']}")
print(f"Analysis: {result['analysis']}")
```

**Output:**

```json
{
  "url": "https://storage.blob.core.windows.net/documents/invoice_nov_2025.pdf",
  "size_bytes": 250880,
  "content_type": "application/pdf",
  "analysis": {
    "document_type": "invoice",
    "vendor": "Contoso Ltd",
    "total_amount": 1245.67,
    "invoice_date": "2025-11-15",
    "line_items": 5
  },
  "search_indexed": true
}
```

### Example 2: Search for Documents

```python
# Semantic search
results = agent.search("urgent invoices from November")

for doc in results:
    print(f"{doc['filename']} - {doc['score']:.2f}")
```

### Example 3: Analyze an Architecture Diagram

```python
# Upload and analyze image
result = agent.upload_file("azure_architecture.png")

print(result['analysis']['description'])
# "This diagram shows a 3-tier architecture with Application Gateway,
#  AKS cluster, and Cosmos DB. Security concerns: database lacks
#  private endpoints, no NSGs on subnets..."
```

---

## How It Works

### 1️⃣ File Upload Flow

```mermaid
graph LR
    A[User uploads file] --> B[Validate file]
    B --> C[Upload to Blob Storage]
    C --> D[Generate metadata]
    D --> E[Analyze with AI]
    E --> F[Index in AI Search]
    F --> G[Return results]
```

**💡 Behind the scenes:**

1. **Validation:** Check file size, type, existence
2. **Upload:** Stream file to Azure Blob Storage with progress tracking
3. **Metadata:** Extract filename, size, content type, upload timestamp
4. **AI Analysis:** Send file to GPT-5.1 for multi-modal analysis
5. **Indexing:** Create searchable document in Azure AI Search
6. **Response:** Return file URL and analysis results

### 2️⃣ Multi-Modal Analysis

For images and PDFs with images:

```python
# The agent encodes the file as base64 and sends to vision model
image_base64 = encode_file_base64(file_path)

response = ai_client.chat.completions.create(
    model="gpt-5.1",
    messages=[
        {
            "role": "user",
            "content": [
                {"type": "text", "text": "Analyze this document and extract key information"},
                {"type": "image_url", "image_url": {"url": f"data:image/png;base64,{image_base64}"}}
            ]
        }
    ]
)
```

### 3️⃣ Search Indexing

Each uploaded file creates a search document:

```json
{
  "id": "doc-12345",
  "filename": "invoice_nov_2025.pdf",
  "content": "Extracted text from file...",
  "metadata": {
    "upload_date": "2025-12-01T10:30:00Z",
    "document_type": "invoice",
    "vendor": "Contoso Ltd",
    "amount": 1245.67
  },
  "content_vector": [0.123, 0.456, ...]  # Semantic embedding
}
```

---

## Testing

### Run All Tests

```bash
pytest tests/ -v --cov --cov-report=term-missing
```

### Test Upload Functionality

```bash
pytest tests/test_upload.py -v
```

### Test with Sample Files

```bash
python agent.py

You: upload examples/sample_invoice.pdf
Agent: ✅ Uploaded sample_invoice.pdf...

You: search for invoices
Agent: Found 1 matching file...
```

---

## Deployment

### Deploy to Azure Container Apps

```bash
# Build container
docker build -t file-upload-agent .

# Push to Azure Container Registry
az acr login --name <your-acr>
docker tag file-upload-agent <your-acr>.azurecr.io/file-upload-agent:v1
docker push <your-acr>.azurecr.io/file-upload-agent:v1

# Deploy to Container Apps
az containerapp create \
  --name file-upload-agent \
  --resource-group <your-rg> \
  --environment <your-env> \
  --image <your-acr>.azurecr.io/file-upload-agent:v1 \
  --target-port 8000 \
  --ingress external \
  --env-vars-file .env
```

---

## Troubleshooting

### Common Issues

**❌ Error: "Blob storage authentication failed"**

**Solution:** Ensure your Azure identity has the `Storage Blob Data Contributor` role:

```bash
az role assignment create \
  --assignee <your-user-or-sp> \
  --role "Storage Blob Data Contributor" \
  --scope /subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<storage-account>
```

**❌ Error: "File too large"**

**Solution:** Increase `MAX_FILE_SIZE_MB` in `.env` or compress the file.

**❌ Error: "AI Search index not found"**

**Solution:** Create the index manually or let the agent auto-create it:

```python
# Auto-create index on first upload
agent = FileUploadAgent(auto_create_index=True)
```

**❌ Error: "Vision model not available"**

**Solution:** Verify your AI Foundry deployment supports multi-modal:

- Use `gpt-5.1`, `gpt-5`, `gpt-4o`, or `gpt-4o-mini`
- Check region availability: [Azure OpenAI Models](https://learn.microsoft.com/azure/ai-services/openai/concepts/models)

---

## Next Steps

**🎓 Learn More:**

- [Multi-Modal Agent Guide](../../docs/microsoft-agent-framework/MULTI_MODAL.md) - Deep dive into vision AI
- [Azure Blob Storage Best Practices](https://learn.microsoft.com/azure/storage/blobs/storage-blobs-introduction)
- [Azure AI Search Documentation](https://learn.microsoft.com/azure/search/)

**🚀 Enhance This Agent:**

1. Add support for video file analysis
2. Implement batch file upload
3. Add file versioning (upload new versions)
4. Create file sharing with SAS tokens
5. Add file expiration and cleanup policies
6. Implement virus scanning before upload

**🔗 Related Samples:**

- [Multi-Modal Agent](../multi-modal-agent/README.md) - Advanced vision AI patterns
- [Agent Evaluation](../agent-evaluation/README.md) - Test file processing quality
- [Hello World Python](../hello-world-python/README.md) - Basic agent structure

---

**Need Help?**

- 📚 [Documentation](../../docs/)
- 💬 [GitHub Issues](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues)
- 📧 Support: ai-lz-support@microsoft.com
