# Agent Evaluation Framework

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Setup Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

A comprehensive evaluation framework for assessing AI agent performance using systematic metrics, test datasets, and visualization dashboards. Build confidence in your agents before production deployment.

---

## 📚 Glossary of Terms

- **Evaluation Metric**: A quantifiable measure of agent performance (e.g., accuracy, latency, cost)
- **Test Dataset**: A collection of queries and expected responses used to evaluate agent behavior
- **Groundedness**: How well an agent's response is supported by factual information from its knowledge base
- **Relevance**: How well an agent's response addresses the user's actual question
- **F1 Score**: A metric combining precision (correctness of positive predictions) and recall (coverage of actual positives)
- **A/B Testing**: Comparing two versions of an agent to determine which performs better
- **Baseline**: A reference point for comparison (e.g., previous agent version or competitor)
- **Regression Testing**: Verifying that new changes don't negatively impact existing functionality

---

## 📖 Table of Contents

1. [What is the Agent Evaluation Framework?](#what-is-the-agent-evaluation-framework)
2. [Why Evaluate AI Agents?](#why-evaluate-ai-agents)
3. [Key Features](#key-features)
4. [Available Metrics](#available-metrics)
5. [Prerequisites](#prerequisites)
6. [Quick Start](#quick-start)
7. [Project Structure](#project-structure)
8. [Configuration](#configuration)
9. [Creating Test Datasets](#creating-test-datasets)
10. [Running Evaluations](#running-evaluations)
11. [Understanding Results](#understanding-results)
12. [A/B Testing](#ab-testing)
13. [Visualization Dashboards](#visualization-dashboards)
14. [Advanced Use Cases](#advanced-use-cases)
15. [Testing](#testing)
16. [Troubleshooting](#troubleshooting)
17. [Next Steps](#next-steps)

---

## What is the Agent Evaluation Framework?

**In Simple Terms:** Think of this as a "report card generator" for your AI agents. Just like students take standardized tests to measure their knowledge, AI agents need systematic evaluation to measure their accuracy, speed, cost-efficiency, and quality. This framework automates that testing process.

The Agent Evaluation Framework provides:

- **6 built-in metrics** to measure different aspects of agent performance
- **Test dataset management** to organize your evaluation queries
- **Automated evaluation** that runs your agent against test data and calculates scores
- **Visualization dashboards** to see results at a glance
- **A/B testing capabilities** to compare different agent versions

**Real-World Example:**
You've built a customer support agent. Before deploying to production, you want to know:

- **Accuracy**: Does it give correct answers? (Target: >90%)
- **Latency**: How fast does it respond? (Target: <3 seconds)
- **Cost**: How much does it cost per 1,000 queries? (Budget: <$5)
- **Groundedness**: Are responses based on facts? (Target: >85%)

This framework measures all of these automatically and generates reports showing whether your agent meets production standards.

---

## Why Evaluate AI Agents?

**Business Impact:**

- **Prevent costly mistakes**: Catch errors before customers see them
- **Optimize costs**: Identify expensive patterns and reduce API usage
- **Measure improvements**: Quantify the impact of changes (e.g., "Version 2.0 is 15% more accurate")
- **Build trust**: Show stakeholders concrete data on agent quality

**Development Benefits:**

- **Regression testing**: Ensure new features don't break existing functionality
- **Model comparison**: Choose the best LLM for your use case (GPT-5.1 vs GPT-4o vs o3-mini)
- **Prompt optimization**: Test different prompts and measure which performs best
- **Performance tracking**: Monitor trends over time (improving vs degrading)

**Production Readiness:**

- **Quality gates**: Only deploy agents that meet minimum quality standards
- **SLA compliance**: Verify latency and accuracy meet service level agreements
- **Cost control**: Prevent budget overruns from expensive API calls
- **User experience**: Ensure responses are fast, accurate, and helpful

---

## Key Features

### 1. **Comprehensive Metrics Suite**

Six metrics covering accuracy, performance, cost, and quality:

- **Accuracy**: Percentage of correct responses
- **Latency**: Response time measurement
- **Cost**: Token usage and API pricing
- **Groundedness**: Factual accuracy using Azure AI Evaluation SDK
- **Relevance**: Response appropriateness for the query
- **F1 Score**: Precision and recall for classification tasks

### 2. **Test Dataset Management**

- JSON-based test datasets with queries and expected answers
- Support for multiple dataset versions (v1.0, v1.1, etc.)
- Ground truth annotations for accuracy measurement
- Metadata tracking (created date, author, purpose)

### 3. **Automated Evaluation Pipeline**

- Run agents against entire test datasets automatically
- Parallel processing for faster evaluation
- Progress tracking with real-time status updates
- Detailed result logging for debugging

### 4. **Visualization Dashboards**

- Interactive charts showing metric trends over time
- Comparison views for A/B testing
- Cost breakdowns by metric and time period
- Exportable reports (PNG, PDF, HTML)

### 5. **A/B Testing Framework**

- Compare two agent versions side-by-side
- Statistical significance testing
- Winner determination with confidence scores
- Detailed difference analysis

---

## Available Metrics

### 1. **Accuracy Metric**

**What it measures:** Percentage of responses that match expected answers

**When to use:**

- Evaluating question-answering agents
- Measuring factual correctness
- Testing knowledge base retrieval

**Example:**

```python
# Test dataset
queries = [
    {"query": "What is the capital of France?", "expected": "Paris"},
    {"query": "What is 2+2?", "expected": "4"}
]

# Agent responses
responses = ["Paris", "4"]

# Accuracy: 100% (2/2 correct)
```

**Scoring:**

- **90-100%**: Excellent - Production ready
- **75-89%**: Good - Minor improvements needed
- **60-74%**: Fair - Significant tuning required
- **<60%**: Poor - Major issues, not production ready

---

### 2. **Latency Metric**

**What it measures:** Time to generate responses (in seconds)

**When to use:**

- Ensuring real-time responsiveness
- Meeting SLA requirements
- Optimizing user experience

**Example:**

```python
# Measure response time for each query
query = "Explain quantum computing"
start_time = time.time()
response = agent.run(query)
latency = time.time() - start_time  # e.g., 2.4 seconds

# Thresholds
# <1s: Excellent (real-time chat)
# 1-3s: Good (acceptable for most use cases)
# 3-5s: Fair (users may notice delay)
# >5s: Poor (unacceptable for interactive use)
```

**Optimization Tips:**

- Use smaller models (gpt-4o-mini vs gpt-5.1) for faster responses
- Reduce max_tokens to limit generation time
- Enable caching for repeated queries
- Use streaming for long responses

---

### 3. **Cost Metric**

**What it measures:** API costs in dollars based on token usage

**When to use:**

- Budget planning and forecasting
- Cost optimization initiatives
- Model selection (balancing cost vs quality)

**Example:**

```python
# Calculate cost per query
query = "Summarize this document: [5000 words]"
response = agent.run(query)

# Token usage
input_tokens = 6500   # ~5000 words + system prompt
output_tokens = 800   # Summary

# Cost calculation (GPT-5.1 pricing)
input_cost = (input_tokens / 1_000_000) * 5.00   # $0.0325
output_cost = (output_tokens / 1_000_000) * 15.00  # $0.0120
total_cost = input_cost + output_cost  # $0.0445 per query

# Monthly estimate: $0.0445 * 10,000 queries = $445/month
```

**Cost Optimization Strategies:**

- Use prompt compression to reduce input tokens
- Set appropriate max_tokens limits
- Choose cost-effective models for simple tasks
- Implement caching for repeated queries

---

### 4. **Groundedness Metric**

**What it measures:** How well responses are supported by source documents

**When to use:**

- RAG (Retrieval-Augmented Generation) applications
- Preventing hallucinations
- Ensuring factual accuracy

**Example:**

```python
# Source document
context = "Azure AI Foundry supports GPT-5.1 and GPT-4o models."

# Query
query = "What models does Azure AI Foundry support?"

# Grounded response (Good - supported by context)
response = "Azure AI Foundry supports GPT-5.1 and GPT-4o models."
# Groundedness score: 95%

# Hallucinated response (Bad - not in context)
response = "Azure AI Foundry supports GPT-5.1, GPT-4o, and Claude 3.5 models."
# Groundedness score: 60% (Claude 3.5 not mentioned in context)
```

**Integration:** Uses Azure AI Evaluation SDK for automated scoring

---

### 5. **Relevance Metric**

**What it measures:** How well responses address the actual user query

**When to use:**

- Evaluating response appropriateness
- Preventing off-topic answers
- Improving user satisfaction

**Example:**

```python
# Query
query = "How do I reset my password?"

# Relevant response (Good)
response = "To reset your password: 1) Click 'Forgot Password' 2) Enter your email..."
# Relevance score: 95%

# Irrelevant response (Bad)
response = "Our company was founded in 2010 and has 500 employees..."
# Relevance score: 10%
```

**Scoring Criteria:**

- Directly answers the question
- Provides actionable information
- Stays on topic
- Appropriate level of detail

---

### 6. **F1 Score Metric**

**What it measures:** Balance between precision and recall for classification

**When to use:**

- Intent classification (routing queries to correct agent)
- Sentiment analysis (positive/negative/neutral)
- Category prediction (support/sales/billing)

**Example:**

```python
# Test data: 100 customer queries to classify
actual_categories = ["support", "support", "sales", "billing", ...]
predicted_categories = ["support", "sales", "sales", "billing", ...]

# Results
true_positives = 85   # Correctly classified
false_positives = 10  # Incorrectly labeled as category
false_negatives = 5   # Missed actual category

# Calculations
precision = 85 / (85 + 10) = 0.895  # 89.5%
recall = 85 / (85 + 5) = 0.944      # 94.4%
f1_score = 2 * (0.895 * 0.944) / (0.895 + 0.944) = 0.919  # 91.9%
```

**Interpretation:**

- **>90%**: Excellent classification performance
- **80-90%**: Good performance
- **70-80%**: Acceptable, improvements recommended
- **<70%**: Poor, needs significant tuning

---

## Prerequisites

**Azure Resources:**

- Azure AI Foundry Project with endpoint
- Model deployment (GPT-4o or GPT-5.1 recommended for evaluation)
- Azure AI Evaluation SDK enabled (for Groundedness/Relevance metrics)

**Software Requirements:**

- Python 3.11 or higher
- Azure CLI (for authentication)
- Git (for version control)

**Optional:**

- Azure Application Insights (for telemetry)
- Jupyter Notebook (for interactive analysis)

---

## Quick Start

**Step 1: Install Dependencies**

```bash
pip install -r requirements.txt
```

**Step 2: Configure Environment**

```bash
# Copy example configuration
cp .env.example .env

# Edit .env with your values
AZURE_AI_FOUNDRY_ENDPOINT=https://your-project.westus.api.azureml.ms
AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5.1
```

**Step 3: Create a Test Dataset**

```bash
# Create sample dataset
python -c "
from datasets.dataset_manager import DatasetManager
dm = DatasetManager()
dm.create_dataset('customer-support-v1', [
    {'query': 'How do I reset my password?', 'expected': 'Click Forgot Password...'},
    {'query': 'What are your business hours?', 'expected': 'Monday-Friday 9am-5pm EST'}
])
"
```

**Step 4: Run Evaluation**

```bash
python evaluator.py --dataset customer-support-v1 --metrics accuracy,latency,cost
```

**Step 5: View Results**
Results are saved to `results/` directory and displayed as:

```
✅ Evaluation Complete

Metrics Summary:
- Accuracy: 92.5%
- Latency: 1.8s (avg)
- Cost: $0.032 per query

📊 Detailed report: results/customer-support-v1_2025-12-01.json
📈 Visualizations: results/customer-support-v1_2025-12-01.html
```

---

## Project Structure

```
agent-evaluation-framework/
├── README.md                  # This file
├── evaluator.py              # Main evaluation orchestrator (300+ lines)
├── config.py                 # Configuration management (100+ lines)
├── requirements.txt          # Python dependencies
├── .env.example              # Environment template
│
├── metrics/                  # Evaluation metrics (400+ lines total)
│   ├── __init__.py
│   ├── accuracy_metric.py    # Accuracy calculation
│   ├── latency_metric.py     # Response time measurement
│   ├── cost_metric.py        # Token usage and pricing
│   ├── groundedness_metric.py # Factual accuracy (Azure AI SDK)
│   ├── relevance_metric.py   # Response appropriateness
│   └── f1_score_metric.py    # Precision/recall for classification
│
├── datasets/                 # Test dataset management
│   ├── __init__.py
│   ├── dataset_manager.py    # CRUD operations for datasets
│   └── samples/              # Example datasets
│       ├── customer-support-v1.json
│       └── knowledge-base-qa-v1.json
│
├── visualizations/           # Result dashboards
│   ├── __init__.py
│   ├── dashboard_generator.py  # Chart creation
│   └── templates/            # HTML templates
│       └── report_template.html
│
├── tests/                    # Unit tests
│   ├── conftest.py
│   ├── test_metrics.py
│   ├── test_evaluator.py
│   └── test_dataset_manager.py
│
└── results/                  # Evaluation outputs (created at runtime)
    ├── customer-support-v1_2025-12-01.json
    └── customer-support-v1_2025-12-01.html
```

---

## Configuration

**Environment Variables (.env):**

| Variable                               | Required | Description                        | Example                                    |
| -------------------------------------- | -------- | ---------------------------------- | ------------------------------------------ |
| `AZURE_AI_FOUNDRY_ENDPOINT`            | ✅ Yes   | Azure AI Foundry project endpoint  | `https://my-project.westus.api.azureml.ms` |
| `AZURE_AI_FOUNDRY_DEPLOYMENT`          | ✅ Yes   | Model deployment name              | `gpt-5.1`                                  |
| `AZURE_APP_INSIGHTS_CONNECTION_STRING` | ❌ No    | Application Insights for telemetry | `InstrumentationKey=...`                   |
| `ENABLE_GROUNDEDNESS_METRIC`           | ❌ No    | Use Azure AI Evaluation SDK        | `true` (default)                           |
| `ENABLE_RELEVANCE_METRIC`              | ❌ No    | Use Azure AI Evaluation SDK        | `true` (default)                           |
| `COST_PER_1M_INPUT_TOKENS`             | ❌ No    | Custom pricing for input tokens    | `5.00` (GPT-5.1 default)                   |
| `COST_PER_1M_OUTPUT_TOKENS`            | ❌ No    | Custom pricing for output tokens   | `15.00` (GPT-5.1 default)                  |
| `LATENCY_THRESHOLD_SECONDS`            | ❌ No    | Warning threshold for slow queries | `3.0`                                      |
| `PARALLEL_EVALUATION_WORKERS`          | ❌ No    | Concurrent evaluation threads      | `5`                                        |

---

## Creating Test Datasets

**Dataset Format (JSON):**

```json
{
  "name": "customer-support-v1",
  "version": "1.0",
  "created": "2025-12-01",
  "author": "DevOps Team",
  "description": "Customer support queries for password resets, billing, and hours",
  "queries": [
    {
      "id": "q1",
      "query": "How do I reset my password?",
      "expected": "Click 'Forgot Password' on the login page, enter your email, and follow the link sent to your inbox.",
      "category": "support",
      "difficulty": "easy"
    },
    {
      "id": "q2",
      "query": "What are your business hours?",
      "expected": "We are open Monday through Friday, 9:00 AM to 5:00 PM EST.",
      "category": "info",
      "difficulty": "easy"
    },
    {
      "id": "q3",
      "query": "How do I dispute a charge on my bill?",
      "expected": "Contact our billing department at billing@company.com or call 1-800-555-0100. Include your account number and the charge date.",
      "category": "billing",
      "difficulty": "medium"
    }
  ]
}
```

**Creating Datasets Programmatically:**

```python
from datasets.dataset_manager import DatasetManager

dm = DatasetManager()

# Create new dataset
dm.create_dataset(
    name="knowledge-base-qa-v1",
    queries=[
        {
            "id": "q1",
            "query": "What is Azure AI Foundry?",
            "expected": "Azure AI Foundry is a unified platform for building, deploying, and managing AI applications.",
            "category": "product-info"
        }
    ],
    metadata={
        "version": "1.0",
        "author": "AI Team",
        "description": "Product knowledge base Q&A"
    }
)

# Load existing dataset
dataset = dm.load_dataset("customer-support-v1")

# Add queries to existing dataset
dm.add_queries("customer-support-v1", [
    {"query": "...", "expected": "..."}
])

# List all datasets
datasets = dm.list_datasets()
print(f"Available datasets: {datasets}")
```

---

## Running Evaluations

**Basic Evaluation:**

```bash
# Evaluate with all metrics
python evaluator.py --dataset customer-support-v1

# Evaluate with specific metrics
python evaluator.py --dataset customer-support-v1 --metrics accuracy,latency,cost

# Evaluate with custom agent
python evaluator.py --dataset customer-support-v1 --agent-path ./my_agent.py
```

**Programmatic Evaluation:**

```python
from evaluator import Evaluator
from config import EvaluationConfig

# Configure evaluation
config = EvaluationConfig.from_env()

# Create evaluator
evaluator = Evaluator(config)

# Run evaluation
results = evaluator.evaluate(
    dataset_name="customer-support-v1",
    metrics=["accuracy", "latency", "cost", "groundedness"],
    agent_instance=my_agent  # Your agent instance
)

# Access results
print(f"Accuracy: {results['accuracy']['score']:.1%}")
print(f"Avg Latency: {results['latency']['average']:.2f}s")
print(f"Total Cost: ${results['cost']['total']:.4f}")
print(f"Groundedness: {results['groundedness']['score']:.1%}")

# Save results
evaluator.save_results(results, "results/my-evaluation.json")
```

**Batch Evaluation:**

```python
# Evaluate multiple datasets
datasets = ["customer-support-v1", "knowledge-base-qa-v1", "billing-queries-v1"]

for dataset_name in datasets:
    results = evaluator.evaluate(dataset_name=dataset_name)
    print(f"{dataset_name}: Accuracy = {results['accuracy']['score']:.1%}")
```

---

## Understanding Results

**Result Structure:**

```json
{
  "evaluation_id": "eval_2025-12-01_14-30-15",
  "dataset": "customer-support-v1",
  "timestamp": "2025-12-01T14:30:15Z",
  "agent_version": "v2.0",
  "metrics": {
    "accuracy": {
      "score": 0.925,
      "correct": 37,
      "total": 40,
      "details": [
        { "query_id": "q1", "correct": true },
        {
          "query_id": "q2",
          "correct": false,
          "reason": "Expected 'Paris', got 'Lyon'"
        }
      ]
    },
    "latency": {
      "average": 1.8,
      "min": 0.9,
      "max": 4.2,
      "p50": 1.7,
      "p95": 3.1,
      "p99": 4.0,
      "threshold_violations": 2
    },
    "cost": {
      "total": 1.28,
      "per_query": 0.032,
      "input_tokens": 45000,
      "output_tokens": 12000,
      "breakdown": {
        "input_cost": 0.225,
        "output_cost": 1.055
      }
    },
    "groundedness": {
      "score": 0.88,
      "queries_evaluated": 40,
      "high_confidence": 35,
      "medium_confidence": 3,
      "low_confidence": 2
    }
  },
  "summary": {
    "passed": true,
    "quality_gate": "production_ready",
    "recommendation": "Agent meets all quality standards for deployment"
  }
}
```

**Quality Gates:**

```python
# Define quality standards
quality_gates = {
    "production_ready": {
        "accuracy": 0.90,      # ≥90% accuracy
        "latency_p95": 3.0,    # 95th percentile <3s
        "cost_per_query": 0.05, # <$0.05 per query
        "groundedness": 0.85    # ≥85% grounded
    },
    "beta_ready": {
        "accuracy": 0.80,
        "latency_p95": 5.0,
        "cost_per_query": 0.10,
        "groundedness": 0.75
    }
}

# Check if agent passes
passed = (
    results['accuracy']['score'] >= quality_gates['production_ready']['accuracy'] and
    results['latency']['p95'] <= quality_gates['production_ready']['latency_p95'] and
    results['cost']['per_query'] <= quality_gates['production_ready']['cost_per_query']
)
```

---

## A/B Testing

**Comparing Two Agent Versions:**

```python
from evaluator import ABTestEvaluator

# Create A/B test evaluator
ab_test = ABTestEvaluator(config)

# Evaluate both versions
results = ab_test.compare(
    dataset_name="customer-support-v1",
    agent_a=current_agent,    # Version 1.0
    agent_b=new_agent,        # Version 2.0
    metrics=["accuracy", "latency", "cost"]
)

# View comparison
print(f"Winner: {results['winner']}")
print(f"Confidence: {results['confidence']:.1%}")
print("\nMetric Comparison:")
print(f"Accuracy:  A={results['agent_a']['accuracy']:.1%}  B={results['agent_b']['accuracy']:.1%}")
print(f"Latency:   A={results['agent_a']['latency']:.2f}s  B={results['agent_b']['latency']:.2f}s")
print(f"Cost:      A=${results['agent_a']['cost']:.4f}  B=${results['agent_b']['cost']:.4f}")

# Statistical significance
if results['statistically_significant']:
    print(f"\n✅ Difference is statistically significant (p-value: {results['p_value']:.4f})")
else:
    print(f"\n⚠️  Difference not statistically significant (p-value: {results['p_value']:.4f})")
```

**Example Output:**

```
Winner: Agent B (Version 2.0)
Confidence: 95.2%

Metric Comparison:
Accuracy:  A=87.5%  B=92.5%  (+5.0 percentage points)
Latency:   A=2.4s   B=1.8s   (-25% faster)
Cost:      A=$0.045 B=$0.032 (-29% cheaper)

✅ Difference is statistically significant (p-value: 0.0012)

Recommendation: Deploy Agent B to production
Estimated impact: +5% accuracy, -25% latency, -29% cost savings
```

---

## Visualization Dashboards

**Generate HTML Dashboard:**

```python
from visualizations.dashboard_generator import DashboardGenerator

generator = DashboardGenerator()

# Generate interactive dashboard
generator.create_dashboard(
    results=evaluation_results,
    output_path="results/dashboard.html"
)

# Open in browser
import webbrowser
webbrowser.open("results/dashboard.html")
```

**Dashboard Features:**

- **Metric Trends**: Line charts showing performance over time
- **Comparison Views**: Side-by-side A/B test results
- **Cost Breakdown**: Pie charts for token usage distribution
- **Latency Distribution**: Histograms showing response time patterns
- **Query Analysis**: Table with per-query results

**Export Options:**

```python
# Export as PNG
generator.export_chart(results, "accuracy_trend.png", chart_type="line")

# Export as PDF report
generator.export_pdf(results, "evaluation_report.pdf")

# Export raw data as CSV
generator.export_csv(results, "evaluation_data.csv")
```

---

## Advanced Use Cases

### 1. **Continuous Evaluation in CI/CD**

```yaml
# .github/workflows/evaluate-agent.yml
name: Agent Evaluation

on: [push, pull_request]

jobs:
  evaluate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Set up Python
        uses: actions/setup-python@v4
        with:
          python-version: "3.11"

      - name: Install dependencies
        run: pip install -r requirements.txt

      - name: Run evaluation
        env:
          AZURE_AI_FOUNDRY_ENDPOINT: ${{ secrets.AI_FOUNDRY_ENDPOINT }}
          AZURE_AI_FOUNDRY_DEPLOYMENT: gpt-5.1
        run: |
          python evaluator.py --dataset regression-tests-v1 --quality-gate production_ready

      - name: Check quality gate
        run: |
          if [ $? -ne 0 ]; then
            echo "❌ Agent failed quality gate"
            exit 1
          fi
          echo "✅ Agent passed quality gate"
```

### 2. **Regression Testing**

```python
# Ensure new changes don't break existing functionality
baseline_results = load_results("results/v1.0_baseline.json")
current_results = evaluator.evaluate("regression-tests-v1")

# Compare against baseline
regression_detector = RegressionDetector()
regressions = regression_detector.detect(baseline_results, current_results)

if regressions:
    print("⚠️  Regressions detected:")
    for metric, change in regressions.items():
        print(f"  {metric}: {change['baseline']:.1%} → {change['current']:.1%} ({change['delta']:+.1%})")
    raise Exception("Quality regression detected")
```

### 3. **Prompt Optimization**

```python
# Test different prompts to find the best one
prompts = [
    "You are a helpful customer support agent.",
    "You are an expert customer support specialist with 10 years of experience.",
    "You are a friendly and knowledgeable support agent. Be concise but thorough."
]

best_prompt = None
best_score = 0

for prompt in prompts:
    agent.system_message = prompt
    results = evaluator.evaluate("customer-support-v1")

    if results['accuracy']['score'] > best_score:
        best_score = results['accuracy']['score']
        best_prompt = prompt

print(f"Best prompt: {best_prompt}")
print(f"Accuracy: {best_score:.1%}")
```

### 4. **Model Selection**

```python
# Compare different models to find best cost/quality balance
models = ["gpt-4o-mini", "gpt-4o", "gpt-5.1"]

for model in models:
    config.ai_foundry_deployment = model
    results = evaluator.evaluate("customer-support-v1")

    print(f"\n{model}:")
    print(f"  Accuracy: {results['accuracy']['score']:.1%}")
    print(f"  Latency: {results['latency']['average']:.2f}s")
    print(f"  Cost: ${results['cost']['per_query']:.4f}")
    print(f"  Quality/Cost Ratio: {results['accuracy']['score'] / results['cost']['per_query']:.0f}")
```

---

## Testing

**Run Unit Tests:**

```bash
# All tests
pytest

# Specific test file
pytest tests/test_metrics.py

# With coverage
pytest --cov=. --cov-report=html

# View coverage report
open htmlcov/index.html
```

**Test Coverage:**

- `test_metrics.py`: Tests for all 6 metrics (30+ tests)
- `test_evaluator.py`: Tests for evaluation orchestrator (15+ tests)
- `test_dataset_manager.py`: Tests for dataset CRUD operations (10+ tests)

**Example Test:**

```python
def test_accuracy_metric():
    """Test accuracy metric calculation."""
    metric = AccuracyMetric()

    # Test data
    expected = ["Paris", "4", "Blue"]
    actual = ["Paris", "5", "Blue"]

    # Calculate accuracy
    result = metric.calculate(expected, actual)

    assert result['score'] == 2/3  # 66.7%
    assert result['correct'] == 2
    assert result['total'] == 3
```

---

## Troubleshooting

### Issue 1: Low Accuracy Scores

**Symptoms:**

- Accuracy <70%
- Many incorrect responses

**Possible Causes:**

1. Poorly designed prompts
2. Insufficient context in RAG
3. Model not suitable for task
4. Expected answers too strict

**Solutions:**

```python
# 1. Improve system prompt
agent.system_message = """
You are an expert customer support agent.
Rules:
- Provide accurate, helpful responses
- Use information from the knowledge base
- Be concise but thorough
- If unsure, say "I don't know" rather than guessing
"""

# 2. Add more context to queries
agent.context_window_size = 8000  # Increase context

# 3. Try different model
config.ai_foundry_deployment = "gpt-5.1"  # More capable model

# 4. Use fuzzy matching for expected answers
from difflib import SequenceMatcher
similarity = SequenceMatcher(None, expected, actual).ratio()
correct = similarity > 0.8  # 80% match threshold
```

### Issue 2: High Latency

**Symptoms:**

- Response times >3 seconds
- Users complaining about slowness

**Solutions:**

```python
# 1. Reduce max_tokens
agent.max_tokens = 500  # Instead of 2000

# 2. Use faster model
config.ai_foundry_deployment = "gpt-4o-mini"  # Faster, cheaper

# 3. Enable response streaming
agent.stream = True  # Show responses as they're generated

# 4. Implement caching
from functools import lru_cache

@lru_cache(maxsize=1000)
def cached_query(query):
    return agent.run(query)
```

### Issue 3: High Costs

**Symptoms:**

- Costs exceeding budget
- Unexpected API charges

**Solutions:**

```python
# 1. Monitor token usage
print(f"Input tokens: {response.usage.prompt_tokens}")
print(f"Output tokens: {response.usage.completion_tokens}")

# 2. Reduce max_tokens
agent.max_tokens = 300  # Limit response length

# 3. Use cheaper model for simple queries
if query_complexity == "simple":
    model = "gpt-4o-mini"  # $0.15/1M tokens
else:
    model = "gpt-5.1"      # $5.00/1M tokens

# 4. Implement rate limiting
from time import sleep
sleep(0.1)  # 100ms delay between queries
```

### Issue 4: Low Groundedness Scores

**Symptoms:**

- Groundedness <70%
- Hallucinated information
- Responses not supported by sources

**Solutions:**

```python
# 1. Emphasize source usage in prompt
system_message = """
CRITICAL: Only use information from the provided context.
If the answer is not in the context, say "I don't have that information."
Never make up facts or guess.
"""

# 2. Add citation requirements
system_message += "Always cite your sources using [Source: document_name]"

# 3. Use lower temperature
agent.temperature = 0.1  # More deterministic, less creative

# 4. Improve retrieval quality
# Ensure RAG returns relevant, accurate documents
search_results = search.query(query, top_k=5, min_score=0.8)
```

---

## Next Steps

**Learn More:**

- [Azure AI Evaluation SDK Documentation](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/evaluations)
- [Agent Development Best Practices](../../docs/AGENT_DEVELOPMENT.md)
- [Performance Optimization Guide](../../docs/PERFORMANCE_OPTIMIZATION.md)

**Enhance This Sample:**

1. Add custom metrics for your domain (e.g., sentiment accuracy, safety scores)
2. Integrate with MLflow for experiment tracking
3. Build automated alerting when metrics degrade
4. Create scheduled evaluations (daily/weekly regression tests)
5. Add support for human evaluation (RLHF - Reinforcement Learning from Human Feedback)
6. Implement drift detection (model performance degradation over time)

**Related Samples:**

- [File Upload Agent](../file-upload-agent/README.md) - Agent with Azure Storage integration
- [Multi-Modal Agent](../multi-modal-agent/README.md) - Vision-enabled AI agent
- [Multi-Agent Orchestration](../multi-agent-orchestration/README.md) - Coordinated agent patterns

---

**Questions or Issues?**

- 📧 Email: ai-support@company.com
- 💬 Teams: AI Development Channel
- 🐛 GitHub Issues: [Report a bug](https://github.com/your-org/ai-landing-zone/issues)

**Built with ❤️ by the AI Development Team**
