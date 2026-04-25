# Microsoft Agent Framework - Multi-Modal Agent Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 30-40 minutes  
**Difficulty Level:** ⭐⭐⭐ Advanced

## Overview

**What is a Multi-Modal Agent?**  
A multi-modal agent can understand and work with multiple types of input - not just text, but also images, documents, diagrams, and more. Think of it like giving your agent eyes in addition to ears - it can now "see" and analyze visual content.

**In Simple Terms:**  
Regular agents can only chat with text:

- **You:** "What's in this image?" → **Agent:** "I can't see images, sorry."

Multi-modal agents can see and understand images:

- **You:** _[Sends architecture diagram]_ "Review this Azure design"
- **Agent:** _[Analyzes image]_ "This diagram shows a 3-tier architecture with Application Gateway, AKS cluster, and Cosmos DB. I notice the database isn't using private endpoints..."

**Real-World Examples:**

- **Architecture Review:** Upload infrastructure diagrams → Agent identifies security issues
- **Document Processing:** Send invoice images → Agent extracts line items and totals
- **Code Analysis:** Screenshot of code → Agent explains what it does and suggests improvements
- **Visual QA:** Photo of error message → Agent diagnoses the problem
- **Report Generation:** Multiple charts/graphs → Agent creates written analysis

**📚 Glossary of Terms:**

- **Multi-Modal** - Ability to process multiple types of input (text + images + video, etc.)
- **Vision** - AI capability to analyze and understand images
- **Image Understanding** - Extracting meaning from pictures (OCR, object detection, scene analysis)
- **Base64** - A way to encode images as text for API transmission
- **OCR (Optical Character Recognition)** - Reading text from images
- **Context Window** - Maximum amount of information (text + images) the model can process at once
- **Token** - For images, one token ≈ one 512x512 pixel tile

---

## Table of Contents

1. [Supported Models](#supported-models)
2. [Basic Multi-Modal Agent](#basic-multi-modal-agent)
3. [Image Processing Patterns](#image-processing-patterns)
4. [Advanced Use Cases](#advanced-use-cases)
5. [Best Practices](#best-practices)
6. [Cost Optimization](#cost-optimization)
7. [Troubleshooting](#troubleshooting)
8. [Next Steps](#next-steps)

---

## Supported Models

### Azure OpenAI Multi-Modal Models (November 2025)

**GPT-5.1 Series** (Recommended for Production)

- **gpt-5.1** - Best for complex reasoning with images (400K tokens context)
- **gpt-5.1-chat** - Optimized for conversational vision tasks (128K tokens context)
- **gpt-5.1-codex** - Specialized for code screenshots and diagrams

**GPT-5 Series**

- **gpt-5** - Advanced multi-modal reasoning (400K tokens context)
- **gpt-5-mini** - Cost-effective multi-modal (128K tokens context)
- **gpt-5-chat** - Enhanced emotional intelligence for image interpretation

**GPT-4.1 Series**

- **gpt-4.1** - Proven reliability for vision tasks (1M+ tokens context)
- **gpt-4.1-mini** - Balanced performance and cost
- **gpt-4.1-nano** - Lightweight for simple image tasks

**o-Series (Reasoning Models)**

- **o4-mini** - Fast reasoning with images (200K tokens context)
- **o3** - Advanced problem-solving with visual input
- **o3-mini** - Cost-effective reasoning

**GPT-4o Series** (Widely Available)

- **gpt-4o** - Excellent multi-modal baseline (128K tokens context)
- **gpt-4o-mini** - Most cost-effective option for simple tasks

**3rd Party Models (via Azure Foundry)**

- **DeepSeek V3.1/R1** - Specialized document processing
- **Llama 4 Maverick** - Open-source alternative
- **Mistral Document AI** - Optimized for document understanding

> **💡 Choosing a Model:**
>
> - **Learning/Testing:** gpt-4o-mini (lowest cost)
> - **Production (general):** gpt-5.1 or gpt-4o (best quality)
> - **Document Processing:** Mistral Document AI or gpt-5.1-codex
> - **Architecture Diagrams:** gpt-5.1 or o3 (best reasoning)

---

## Basic Multi-Modal Agent

### Python Example: Image Analysis Agent

**Step 1: Install Required Packages** 📥

```bash
pip install agent-framework-azure-ai --pre
pip install pillow  # For image processing
```

**Step 2: Create Multi-Modal Agent** 🎨

```python
"""Basic multi-modal agent that can analyze images."""
from agent_framework import Agent, AgentConfig
from azure.identity import DefaultAzureCredential
import base64
import os
from pathlib import Path

# Create agent with vision-capable model
credential = DefaultAzureCredential()

config = AgentConfig(
    name="vision-agent",
    endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
    deployment="gpt-5.1",  # Multi-modal model
    credential=credential,
    instructions="""You are a helpful AI assistant with vision capabilities.
    When analyzing images:
    1. Describe what you see in detail
    2. Identify any text, objects, or patterns
    3. Answer questions about the image content
    4. Provide insights or recommendations based on what you observe
    """
)

agent = Agent(config=config)
```

**Step 3: Send Image to Agent** 📸

```python
"""Send image for analysis."""

def encode_image(image_path: str) -> str:
    """
    Convert image file to base64 string.

    Args:
        image_path: Path to image file

    Returns:
        Base64 encoded image string
    """
    with open(image_path, "rb") as image_file:
        return base64.b64encode(image_file.read()).decode('utf-8')

# Load and encode image
image_path = "architecture_diagram.png"
image_base64 = encode_image(image_path)

# Send to agent
response = agent.run(
    prompt="Please analyze this Azure architecture diagram and identify any security concerns.",
    images=[image_base64]  # Can send multiple images
)

print(response)
```

**Example Output:**

```
This architecture diagram shows a 3-tier web application deployed on Azure:

Architecture Overview:
- Azure Application Gateway (entry point)
- Azure Kubernetes Service cluster (3 nodes)
- Azure Cosmos DB (database)

Security Concerns Identified:
1. ⚠️ Cosmos DB is not using private endpoints - database is internet-accessible
2. ⚠️ No Network Security Groups shown on the AKS subnet
3. ⚠️ Application Gateway doesn't show WAF enabled
4. ⚠️ No Azure Key Vault for secrets management

Recommendations:
1. Enable private endpoints for Cosmos DB
2. Add NSGs with restrictive rules
3. Enable WAF on Application Gateway
4. Add Key Vault for managing secrets and certificates
```

> **✅ Success Check:** If the agent describes your image content, it's working!

---

## Image Processing Patterns

### Pattern 1: Document Understanding

Extract information from invoices, forms, receipts:

```python
"""Extract data from invoice images."""

config = AgentConfig(
    name="invoice-processor",
    deployment="gpt-5.1",  # Good for structured data
    credential=credential,
    instructions="""You are an invoice processing assistant.
    Extract the following from invoice images:
    - Invoice number
    - Date
    - Vendor name
    - Line items (description, quantity, price)
    - Subtotal, tax, and total

    Return data in JSON format.
    """
)

agent = Agent(config=config)

# Process invoice
invoice_image = encode_image("invoice.jpg")
response = agent.run(
    prompt="Extract all data from this invoice in JSON format.",
    images=[invoice_image]
)

# Response will be structured JSON
import json
invoice_data = json.loads(response)
print(f"Invoice #{invoice_data['invoice_number']}")
print(f"Total: ${invoice_data['total']}")
```

### Pattern 2: Diagram Analysis

Analyze architecture diagrams, flowcharts, network maps:

```python
"""Analyze technical diagrams."""

config = AgentConfig(
    name="diagram-analyzer",
    deployment="gpt-5.1",  # Best for complex reasoning
    credential=credential,
    instructions="""You are an Azure solutions architect.
    When analyzing architecture diagrams:
    1. Identify all Azure services used
    2. Describe data flow and connections
    3. Assess against Well-Architected Framework (security, reliability, performance, cost)
    4. Provide specific, actionable recommendations
    """
)

agent = Agent(config=config)

diagram = encode_image("azure_architecture.png")
response = agent.run(
    prompt="""Analyze this architecture diagram and provide:
    1. List of Azure services
    2. Data flow description
    3. Well-Architected Framework assessment
    4. Top 3 recommendations
    """,
    images=[diagram]
)
```

### Pattern 3: Code Screenshot Analysis

Review code from screenshots or photos:

```python
"""Analyze code screenshots."""

config = AgentConfig(
    name="code-reviewer",
    deployment="gpt-5.1-codex",  # Optimized for code
    credential=credential,
    instructions="""You are a senior software engineer.
    When reviewing code from screenshots:
    1. Identify the programming language
    2. Explain what the code does
    3. Find potential bugs or security issues
    4. Suggest improvements
    5. Comment on code style and best practices
    """
)

agent = Agent(config=config)

code_screenshot = encode_image("code_snippet.png")
response = agent.run(
    prompt="Review this code and identify any issues or improvements.",
    images=[code_screenshot]
)
```

### Pattern 4: Multi-Image Comparison

Compare before/after, side-by-side analysis:

```python
"""Compare multiple images."""

config = AgentConfig(
    name="comparison-agent",
    deployment="gpt-5.1",
    credential=credential,
    instructions="Compare images and identify differences, improvements, or changes."
)

agent = Agent(config=config)

# Send multiple images
before_image = encode_image("design_v1.png")
after_image = encode_image("design_v2.png")

response = agent.run(
    prompt="Compare these two architecture designs. What changed between version 1 and version 2? Are the changes improvements?",
    images=[before_image, after_image]
)
```

---

## Advanced Use Cases

### Use Case 1: Visual QA System

Build a system that answers questions about images:

```python
"""Visual question-answering system."""
from typing import List, Dict
import streamlit as st  # For UI

class VisualQAAgent:
    """Agent for answering questions about images."""

    def __init__(self):
        self.credential = DefaultAzureCredential()
        self.config = AgentConfig(
            name="visual-qa",
            deployment="gpt-5.1",
            credential=self.credential,
            instructions="Answer questions about images accurately and in detail."
        )
        self.agent = Agent(config=self.config)
        self.image_cache = {}

    def load_image(self, image_path: str) -> str:
        """Load and cache image."""
        if image_path not in self.image_cache:
            self.image_cache[image_path] = encode_image(image_path)
        return self.image_cache[image_path]

    def ask(self, question: str, image_path: str) -> str:
        """Ask question about an image."""
        image_base64 = self.load_image(image_path)
        response = self.agent.run(prompt=question, images=[image_base64])
        return response

# Use it
qa_agent = VisualQAAgent()

# Ask multiple questions about same image
print(qa_agent.ask("What Azure services are in this diagram?", "arch.png"))
print(qa_agent.ask("Is this design highly available?", "arch.png"))
print(qa_agent.ask("What would the monthly cost be?", "arch.png"))
```

### Use Case 2: Batch Document Processing

Process multiple documents efficiently:

```python
"""Process multiple documents in batch."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import List, Dict
import json

class BatchDocumentProcessor:
    """Process multiple documents with multi-modal agent."""

    def __init__(self, deployment: str = "gpt-5.1"):
        self.credential = DefaultAzureCredential()
        self.config = AgentConfig(
            name="batch-processor",
            deployment=deployment,
            credential=self.credential,
            instructions="""Extract key information from documents.
            Return JSON with: document_type, key_fields, summary.
            """
        )
        self.agent = Agent(config=self.config)

    def process_document(self, image_path: str) -> Dict:
        """Process single document."""
        try:
            image_base64 = encode_image(image_path)
            response = self.agent.run(
                prompt="Extract all key information from this document in JSON format.",
                images=[image_base64]
            )

            return {
                "file": image_path,
                "status": "success",
                "data": json.loads(response)
            }
        except Exception as e:
            return {
                "file": image_path,
                "status": "error",
                "error": str(e)
            }

    def process_batch(self, image_paths: List[str], max_workers: int = 5) -> List[Dict]:
        """Process multiple documents in parallel."""
        with ThreadPoolExecutor(max_workers=max_workers) as executor:
            results = list(executor.map(self.process_document, image_paths))
        return results

# Use it
processor = BatchDocumentProcessor()

# Process directory of invoices
invoice_dir = Path("invoices")
invoice_files = [str(f) for f in invoice_dir.glob("*.jpg")]

results = processor.process_batch(invoice_files, max_workers=3)

# Save results
with open("processing_results.json", "w") as f:
    json.dump(results, f, indent=2)

print(f"Processed {len(results)} documents")
print(f"Successful: {sum(1 for r in results if r['status'] == 'success')}")
print(f"Errors: {sum(1 for r in results if r['status'] == 'error')}")
```

### Use Case 3: Architecture Review Automation

Automated Azure architecture review:

```python
"""Automated architecture diagram review."""
from dataclasses import dataclass
from typing import List

@dataclass
class ReviewFinding:
    """Architecture review finding."""
    severity: str  # critical, warning, info
    category: str  # security, reliability, performance, cost
    title: str
    description: str
    recommendation: str

class ArchitectureReviewer:
    """Automated architecture review agent."""

    def __init__(self):
        self.credential = DefaultAzureCredential()
        self.config = AgentConfig(
            name="architecture-reviewer",
            deployment="gpt-5.1",
            credential=self.credential,
            instructions="""You are an Azure solutions architect expert.
            Review architecture diagrams against Microsoft Well-Architected Framework.

            For each finding, provide:
            - severity: critical, warning, or info
            - category: security, reliability, performance, cost, or operations
            - title: Short description
            - description: Detailed explanation
            - recommendation: Specific action to take

            Return findings as JSON array.
            """
        )
        self.agent = Agent(config=self.config)

    def review(self, diagram_path: str) -> List[ReviewFinding]:
        """Review architecture diagram."""
        diagram = encode_image(diagram_path)

        response = self.agent.run(
            prompt="""Review this Azure architecture diagram.
            Identify issues and recommendations across:
            1. Security (authentication, network isolation, encryption)
            2. Reliability (redundancy, failover, backup)
            3. Performance (scaling, caching, latency)
            4. Cost (right-sizing, reserved capacity, waste)
            5. Operations (monitoring, logging, automation)

            Return findings as JSON array.
            """,
            images=[diagram]
        )

        findings_data = json.loads(response)
        findings = [ReviewFinding(**f) for f in findings_data]

        return findings

    def generate_report(self, findings: List[ReviewFinding]) -> str:
        """Generate review report."""
        critical = [f for f in findings if f.severity == "critical"]
        warnings = [f for f in findings if f.severity == "warning"]
        info = [f for f in findings if f.severity == "info"]

        report = f"""
# Architecture Review Report

## Summary
- Critical Issues: {len(critical)}
- Warnings: {len(warnings)}
- Informational: {len(info)}

## Critical Issues (Must Fix)
"""
        for f in critical:
            report += f"""
### {f.title}
**Category:** {f.category}
**Description:** {f.description}
**Recommendation:** {f.recommendation}
"""

        report += "\n## Warnings (Should Fix)\n"
        for f in warnings:
            report += f"- **{f.title}** ({f.category}): {f.recommendation}\n"

        return report

# Use it
reviewer = ArchitectureReviewer()
findings = reviewer.review("proposed_architecture.png")
report = reviewer.generate_report(findings)

# Save report
with open("architecture_review.md", "w") as f:
    f.write(report)

print(f"Review complete. Found {len(findings)} issues.")
```

---

## Best Practices

### 1. Image Quality Matters

**✅ Good:**

- High resolution (at least 1024x1024 for diagrams)
- Clear, focused images
- Good lighting (for photos)
- Straight angles (not skewed)

**❌ Avoid:**

- Blurry or low-resolution images
- Poor lighting
- Rotated or skewed images
- Too much text in tiny font

### 2. Optimize Image Size

```python
"""Resize large images before sending."""
from PIL import Image
import io

def optimize_image(image_path: str, max_size: int = 2048) -> str:
    """
    Resize image if larger than max_size.

    Args:
        image_path: Path to image
        max_size: Maximum width/height in pixels

    Returns:
        Base64 encoded optimized image
    """
    img = Image.open(image_path)

    # Calculate new size maintaining aspect ratio
    width, height = img.size
    if width > max_size or height > max_size:
        if width > height:
            new_width = max_size
            new_height = int(height * (max_size / width))
        else:
            new_height = max_size
            new_width = int(width * (max_size / height))

        img = img.resize((new_width, new_height), Image.LANCZOS)

    # Convert to base64
    buffer = io.BytesIO()
    img.save(buffer, format=img.format or "PNG")
    return base64.b64encode(buffer.getvalue()).decode('utf-8')
```

### 3. Provide Context in Prompts

**❌ Vague:**

```python
response = agent.run("What's in this image?", images=[img])
```

**✅ Specific:**

```python
response = agent.run(
    """This is an Azure architecture diagram for an e-commerce application.
    Please:
    1. Identify all Azure services
    2. Describe the data flow from user to database
    3. List security controls you can see
    4. Suggest 3 improvements for high availability
    """,
    images=[img]
)
```

### 4. Handle Multiple Images Thoughtfully

```python
"""Send multiple images with clear context."""

response = agent.run(
    prompt="""I'm sending 3 images:
    1. Current architecture (image 1)
    2. Proposed architecture (image 2)
    3. Network diagram (image 3)

    Compare the current and proposed architectures.
    Verify that the network diagram supports the proposed design.
    """,
    images=[current_arch, proposed_arch, network_diagram]
)
```

---

## Cost Optimization

### Understanding Image Costs

**Token Calculation:**

- Images are divided into 512x512 tiles
- Each tile ≈ 170 tokens
- A 2048x2048 image = 16 tiles = ~2,720 tokens

**Example Costs (GPT-4o):**

- 1024x1024 image = 4 tiles = ~680 tokens = ~$0.0017 per image
- 2048x2048 image = 16 tiles = ~2,720 tokens = ~$0.0068 per image

### Cost-Saving Strategies

**1. Use Smaller Images When Possible**

```python
"""Resize based on use case."""

# For simple object detection
small_image = optimize_image("photo.jpg", max_size=1024)  # 680 tokens

# For detailed diagram analysis
large_image = optimize_image("architecture.png", max_size=2048)  # 2,720 tokens
```

**2. Cache Image Analysis Results**

```python
"""Cache results to avoid reprocessing."""
from functools import lru_cache
import hashlib

def get_image_hash(image_path: str) -> str:
    """Get hash of image file."""
    with open(image_path, "rb") as f:
        return hashlib.md5(f.read()).hexdigest()

# Simple cache
analysis_cache = {}

def analyze_with_cache(image_path: str, question: str) -> str:
    """Analyze image with caching."""
    cache_key = f"{get_image_hash(image_path)}_{question}"

    if cache_key in analysis_cache:
        print("✅ Using cached result")
        return analysis_cache[cache_key]

    # Process image
    image = encode_image(image_path)
    result = agent.run(prompt=question, images=[image])

    # Cache result
    analysis_cache[cache_key] = result
    return result
```

**3. Choose Cost-Effective Models**

| Model       | Input Cost (per 1M tokens) | Best For                      |
| ----------- | -------------------------- | ----------------------------- |
| gpt-4o-mini | $0.15                      | Simple image tasks, testing   |
| gpt-4o      | $2.50                      | General multi-modal work      |
| gpt-5-mini  | $1.50                      | Balanced cost/performance     |
| gpt-5.1     | $5.00                      | Complex reasoning, production |

```python
"""Use cheaper models for simple tasks."""

# Simple OCR - use gpt-4o-mini
ocr_agent = Agent(AgentConfig(deployment="gpt-4o-mini", ...))
text = ocr_agent.run("Extract all text from this image", images=[receipt])

# Complex analysis - use gpt-5.1
architect_agent = Agent(AgentConfig(deployment="gpt-5.1", ...))
review = architect_agent.run("Full architecture review", images=[diagram])
```

---

## Troubleshooting

### Agent Can't See Image

**Problem:** Agent responds "I cannot see any image" or ignores image content.

**Solutions:**

1. **Check image encoding:**

   ```python
   # Verify base64 encoding
   image_base64 = encode_image("test.jpg")
   print(f"Encoded length: {len(image_base64)}")  # Should be > 1000
   print(f"Starts with: {image_base64[:50]}")  # Should be alphanumeric
   ```

2. **Verify model supports vision:**

   ```python
   # Use vision-capable model
   config = AgentConfig(
       deployment="gpt-5.1",  # ✅ Supports vision
       # NOT "gpt-3.5-turbo"  # ❌ Text-only
   )
   ```

3. **Check image format:**

   ```python
   from PIL import Image

   # Convert to supported format if needed
   img = Image.open("diagram.webp")
   img.save("diagram.png", "PNG")  # Convert to PNG
   ```

### Poor Image Understanding

**Problem:** Agent misinterprets or misses details in images.

**Solutions:**

1. **Improve image quality:**

   ```python
   # Increase resolution
   img = optimize_image("diagram.jpg", max_size=2048)  # Instead of 1024
   ```

2. **Add more context:**

   ```python
   response = agent.run(
       prompt="""This is an Azure architecture diagram drawn in Visio.
       The blue boxes are VMs, green circles are databases.
       Please analyze the architecture.
       """,
       images=[diagram]
   )
   ```

3. **Use stronger model:**
   ```python
   # Switch from gpt-4o to gpt-5.1
   config = AgentConfig(deployment="gpt-5.1", ...)
   ```

### Rate Limits / Errors

**Problem:** Getting 429 errors or timeouts.

**Solutions:**

1. **Add retry logic:**

   ```python
   from tenacity import retry, stop_after_attempt, wait_exponential

   @retry(
       stop=stop_after_attempt(3),
       wait=wait_exponential(multiplier=1, min=4, max=10)
   )
   def analyze_with_retry(prompt: str, images: List[str]) -> str:
       """Analyze with automatic retry."""
       return agent.run(prompt=prompt, images=images)
   ```

2. **Reduce batch size:**
   ```python
   # Process fewer images concurrently
   processor.process_batch(files, max_workers=2)  # Instead of 5
   ```

---

## Next Steps

Now that you can build multi-modal agents, explore:

- **[Agent Evaluation](EVALUATION.md)** - Test your agent's vision accuracy
- **[Workflow Patterns](WORKFLOW_PATTERNS.md)** - Build complex multi-step visual workflows
- **[Production Deployment](../deployment/production-guide.md)** - Deploy vision agents to Azure
- **[Cost Management](../deployment/cost-optimization.md)** - Optimize multi-modal agent costs

---

## Resources

- [Azure OpenAI Vision Documentation](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/gpt-with-vision)
- [GPT-5.1 Vision Capabilities](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/models#gpt-51)
- [Image Token Calculation Guide](https://platform.openai.com/docs/guides/vision/calculating-costs)
- [Azure AI Vision Service](https://learn.microsoft.com/en-us/azure/ai-services/computer-vision/)
