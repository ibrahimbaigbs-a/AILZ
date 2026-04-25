# Microsoft Agent Framework - Agent Evaluation Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 35-45 minutes  
**Difficulty Level:** ⭐⭐⭐ Advanced

## Overview

**What is Agent Evaluation?**  
Agent evaluation means systematically testing your AI agent to measure how well it performs specific tasks. Think of it like conducting quality assurance testing on software - you check if the agent gives correct answers, handles errors gracefully, and performs consistently across different scenarios.

**In Simple Terms:**  
You wouldn't release a mobile app without testing it first. Agent evaluation is the same idea - test your agent with sample questions/tasks, measure the quality of responses, and fix issues before deploying to production.

**Real-World Example:**

**Without Evaluation:**

```
Deploy agent → Users report incorrect answers → Scramble to fix → Repeat
```

**With Evaluation:**

```
Build agent → Test with 100 sample questions →
Measure accuracy (85%) → Improve prompts → Retest (95%) →
Deploy confidently
```

**📚 Glossary of Terms:**

- **Evaluation** - Systematic testing of agent performance
- **Metrics** - Measurements of quality (accuracy, relevance, coherence)
- **Test Dataset** - Collection of sample inputs for testing
- **Ground Truth** - Known correct answers for comparison
- **Benchmark** - Standard test to compare performance
- **Evaluator** - AI model that judges response quality
- **F1 Score** - Metric balancing precision and recall

---

## Table of Contents

1. [Why Evaluate Agents](#why-evaluate-agents)
2. [Evaluation Metrics](#evaluation-metrics)
3. [Creating Test Datasets](#creating-test-datasets)
4. [Basic Evaluation](#basic-evaluation)
5. [Advanced Evaluation Patterns](#advanced-evaluation-patterns)
6. [Custom Evaluators](#custom-evaluators)
7. [Production Monitoring](#production-monitoring)
8. [Next Steps](#next-steps)

---

## Why Evaluate Agents

**✅ Benefits:**

- **Catch Problems Early** - Find issues before users do
- **Measure Improvements** - Know if prompt changes actually help
- **Compare Approaches** - Test different models or configurations
- **Build Confidence** - Deploy with data-backed quality assurance
- **Track Regression** - Detect when updates break existing functionality

**📊 What to Measure:**

- **Accuracy** - Are answers factually correct?
- **Relevance** - Do responses address the question?
- **Coherence** - Are responses well-structured and clear?
- **Groundedness** - Are claims backed by provided context?
- **Safety** - Do responses avoid harmful content?
- **Performance** - How fast and cost-effective is the agent?

---

## Evaluation Metrics

### Built-in Evaluators (Azure AI Evaluation SDK)

```python
"""Use Azure AI evaluation metrics."""
from azure.ai.evaluation import (
    GroundednessEvaluator,
    RelevanceEvaluator,
    CoherenceEvaluator,
    FluencyEvaluator,
    SimilarityEvaluator
)
from azure.identity import DefaultAzureCredential
import os

# Initialize evaluators
credential = DefaultAzureCredential()

evaluators = {
    "groundedness": GroundednessEvaluator(
        credential=credential,
        azure_ai_project={
            "subscription_id": os.getenv("AZURE_SUBSCRIPTION_ID"),
            "resource_group_name": os.getenv("AZURE_RESOURCE_GROUP"),
            "project_name": os.getenv("AZURE_AI_PROJECT_NAME")
        }
    ),
    "relevance": RelevanceEvaluator(credential=credential),
    "coherence": CoherenceEvaluator(credential=credential),
    "fluency": FluencyEvaluator(credential=credential),
    "similarity": SimilarityEvaluator(credential=credential)
}

# Example evaluation
result = evaluators["groundedness"](
    query="What is the capital of France?",
    response="The capital of France is Paris, located in the north-central part of the country.",
    context="France is a country in Western Europe. Its capital and largest city is Paris."
)

print(f"Groundedness Score: {result['score']}")  # 0-5 scale
print(f"Reasoning: {result['reasoning']}")
```

**Metric Explanations:**

| Metric           | What It Measures            | Score Range | Example Use Case                                    |
| ---------------- | --------------------------- | ----------- | --------------------------------------------------- |
| **Groundedness** | Claims supported by context | 1-5         | RAG systems - verify answers use provided docs      |
| **Relevance**    | Response addresses query    | 1-5         | Customer support - check if answer matches question |
| **Coherence**    | Response is well-structured | 1-5         | Content generation - ensure readable output         |
| **Fluency**      | Natural language quality    | 1-5         | Chatbots - verify human-like responses              |
| **Similarity**   | Match to reference answer   | 0-1         | Q&A systems - compare against known good answers    |

---

## Creating Test Datasets

### Example Test Dataset Structure

```python
"""Create evaluation test dataset."""
test_dataset = [
    {
        "query": "What are the business hours?",
        "expected_answer": "Monday-Friday 9am-5pm, Saturday 10am-2pm, Closed Sunday",
        "context": "Our store is open Monday through Friday from 9:00 AM to 5:00 PM, Saturdays from 10:00 AM to 2:00 PM, and closed on Sundays.",
        "tags": ["hours", "basic_info"]
    },
    {
        "query": "How do I return a product?",
        "expected_answer": "Returns accepted within 30 days with receipt. Contact support@example.com to initiate.",
        "context": "We accept returns within 30 days of purchase. Please email support@example.com with your order number and reason for return.",
        "tags": ["returns", "policy"]
    },
    {
        "query": "What payment methods do you accept?",
        "expected_answer": "Visa, Mastercard, American Express, PayPal, and Apple Pay",
        "context": "Accepted payment methods: All major credit cards (Visa, Mastercard, American Express), PayPal, and Apple Pay.",
        "tags": ["payment", "basic_info"]
    }
]

# Save as JSON for reuse
import json
with open("test_dataset.json", "w") as f:
    json.dump(test_dataset, f, indent=2)
```

**✅ Good Test Dataset:**

- Covers common scenarios (80% of expected queries)
- Includes edge cases (unusual but valid queries)
- Has diverse question types (factual, instructional, comparison)
- Represents real user questions
- Size: 50-100 examples for initial testing, 500+ for production

---

## Basic Evaluation

### Evaluate Agent Responses

```python
"""Run basic evaluation on agent."""
from agent_framework import Agent, AgentConfig
from azure.ai.evaluation import evaluate
from azure.identity import DefaultAzureCredential
import os

class CustomerSupportAgent:
    """Customer support agent for evaluation."""

    def __init__(self):
        credential = DefaultAzureCredential()
        config = AgentConfig(
            name="support-agent",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            deployment="gpt-5.1",
            credential=credential,
            instructions="""You are a customer support agent.

            Use provided context to answer questions accurately.
            If information is not in context, say "I don't have that information."
            Be helpful, concise, and professional.
            """
        )
        self.agent = Agent(config=config)

    def answer(self, query: str, context: str) -> str:
        """Generate answer for query."""
        prompt = f"""Context: {context}

Question: {query}

Answer based only on the provided context."""

        return self.agent.run(prompt)

# Load test dataset
with open("test_dataset.json") as f:
    test_data = json.load(f)

# Create agent
agent = CustomerSupportAgent()

# Run evaluation
from azure.ai.evaluation import evaluate

result = evaluate(
    data=test_data,
    evaluators={
        "groundedness": GroundednessEvaluator(credential=DefaultAzureCredential()),
        "relevance": RelevanceEvaluator(credential=DefaultAzureCredential()),
        "coherence": CoherenceEvaluator(credential=DefaultAzureCredential())
    },
    evaluator_config={
        "default": {
            "query": "${data.query}",
            "response": "${target.response}",
            "context": "${data.context}"
        }
    },
    azure_ai_project={
        "subscription_id": os.getenv("AZURE_SUBSCRIPTION_ID"),
        "resource_group_name": os.getenv("AZURE_RESOURCE_GROUP"),
        "project_name": os.getenv("AZURE_AI_PROJECT_NAME")
    },
    output_path="./evaluation_results"
)

# View results
print(f"\n📊 Evaluation Results:")
print(f"   Groundedness: {result['metrics']['groundedness']:.2f}/5")
print(f"   Relevance: {result['metrics']['relevance']:.2f}/5")
print(f"   Coherence: {result['metrics']['coherence']:.2f}/5")

# Detailed results saved to ./evaluation_results/
```

**Example Output:**

```
📊 Evaluation Results:
   Groundedness: 4.2/5
   Relevance: 4.5/5
   Coherence: 4.7/5

✅ Evaluation complete! Results saved to ./evaluation_results/
   - summary.json (aggregate metrics)
   - details.jsonl (per-example results)
   - studio_url.txt (view in Azure AI Foundry)
```

---

## Advanced Evaluation Patterns

### Pattern 1: Comparative Evaluation (A/B Testing)

```python
"""Compare two agent configurations."""

class EvaluationComparison:
    """Compare performance of different agent versions."""

    def __init__(self, test_data: list):
        self.test_data = test_data
        self.credential = DefaultAzureCredential()

    def create_agent(self, model: str, instructions: str) -> Agent:
        """Create agent with specific configuration."""
        config = AgentConfig(
            name=f"agent-{model}",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            deployment=model,
            credential=self.credential,
            instructions=instructions
        )
        return Agent(config=config)

    def evaluate_configuration(self, agent: Agent, config_name: str) -> dict:
        """Evaluate specific configuration."""
        print(f"\n🔄 Evaluating: {config_name}")

        results = []
        for item in self.test_data:
            response = agent.run(
                f"Context: {item['context']}\nQuestion: {item['query']}"
            )
            results.append({
                "query": item["query"],
                "response": response,
                "context": item["context"]
            })

        # Run evaluation
        eval_result = evaluate(
            data=results,
            evaluators={
                "groundedness": GroundednessEvaluator(credential=self.credential),
                "relevance": RelevanceEvaluator(credential=self.credential)
            },
            output_path=f"./results_{config_name}"
        )

        return {
            "config": config_name,
            "groundedness": eval_result["metrics"]["groundedness"],
            "relevance": eval_result["metrics"]["relevance"]
        }

    def compare(self) -> dict:
        """Compare multiple configurations."""

        configs = [
            {
                "name": "gpt-4o-baseline",
                "model": "gpt-4o",
                "instructions": "Answer questions based on context."
            },
            {
                "name": "gpt-5.1-detailed",
                "model": "gpt-5.1",
                "instructions": "Answer questions using ONLY the provided context. Cite specific details. If uncertain, acknowledge limitations."
            }
        ]

        results = []
        for config in configs:
            agent = self.create_agent(config["model"], config["instructions"])
            result = self.evaluate_configuration(agent, config["name"])
            results.append(result)

        # Compare results
        print(f"\n📊 Comparison Results:")
        for r in results:
            print(f"\n{r['config']}:")
            print(f"  Groundedness: {r['groundedness']:.2f}")
            print(f"  Relevance: {r['relevance']:.2f}")

        # Determine winner
        best = max(results, key=lambda x: x["groundedness"] + x["relevance"])
        print(f"\n🏆 Best Configuration: {best['config']}")

        return results

# Usage
with open("test_dataset.json") as f:
    test_data = json.load(f)

comparison = EvaluationComparison(test_data)
results = comparison.compare()
```

### Pattern 2: Error Analysis

```python
"""Analyze evaluation failures."""

class ErrorAnalyzer:
    """Analyze and categorize evaluation errors."""

    def analyze_results(self, results_path: str) -> dict:
        """Analyze evaluation results for patterns."""
        import pandas as pd

        # Load detailed results
        df = pd.read_json(f"{results_path}/details.jsonl", lines=True)

        # Find low-scoring responses
        failures = df[df["groundedness.score"] < 3]

        print(f"\n🔍 Error Analysis:")
        print(f"   Total examples: {len(df)}")
        print(f"   Failed (score <3): {len(failures)}")
        print(f"   Failure rate: {len(failures)/len(df)*100:.1f}%")

        # Categorize failures
        categories = {
            "hallucination": [],
            "incomplete": [],
            "irrelevant": []
        }

        for idx, row in failures.iterrows():
            reasoning = row.get("groundedness.reasoning", "").lower()

            if "not supported" in reasoning or "fabricated" in reasoning:
                categories["hallucination"].append(row)
            elif "partial" in reasoning or "incomplete" in reasoning:
                categories["incomplete"].append(row)
            elif "off-topic" in reasoning or "irrelevant" in reasoning:
                categories["irrelevant"].append(row)

        # Report categories
        print(f"\n📋 Failure Categories:")
        for category, items in categories.items():
            print(f"   {category}: {len(items)} ({len(items)/len(failures)*100:.0f}%)")

        # Show examples
        print(f"\n❌ Example Failures:")
        for i, row in failures.head(3).iterrows():
            print(f"\nQuery: {row['inputs.query']}")
            print(f"Response: {row['inputs.response'][:100]}...")
            print(f"Score: {row['groundedness.score']}")
            print(f"Issue: {row['groundedness.reasoning']}")

        return {
            "total": len(df),
            "failures": len(failures),
            "categories": {k: len(v) for k, v in categories.items()}
        }

# Usage
analyzer = ErrorAnalyzer()
analysis = analyzer.analyze_results("./evaluation_results")
```

---

## Custom Evaluators

### Create Domain-Specific Evaluator

```python
"""Custom evaluator for specific domain."""
from azure.ai.evaluation import Evaluator

class ComplianceEvaluator(Evaluator):
    """Check if responses comply with company policies."""

    def __init__(self, policy_document: str):
        self.policy_document = policy_document
        self.credential = DefaultAzureCredential()

        # Create judge agent
        config = AgentConfig(
            name="compliance-judge",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            deployment="gpt-5.1",
            credential=self.credential,
            instructions=f"""You evaluate if customer support responses comply with company policy.

Company Policy:
{policy_document}

Rate compliance from 1-5:
5 = Fully compliant, accurate policy references
4 = Mostly compliant, minor omissions
3 = Partially compliant, some policy violations
2 = Mostly non-compliant
1 = Completely violates policy

Explain your reasoning.
"""
        )
        self.judge = Agent(config=config)

    def __call__(self, query: str, response: str) -> dict:
        """Evaluate response compliance."""

        prompt = f"""Query: {query}

Response to evaluate: {response}

Is this response compliant with company policy? Rate 1-5 and explain."""

        result = self.judge.run(prompt)

        # Parse score from response (simplified)
        score = self._extract_score(result)

        return {
            "score": score,
            "reasoning": result
        }

    def _extract_score(self, text: str) -> int:
        """Extract numeric score from response."""
        import re
        match = re.search(r'(?:score|rating).*?(\d)', text.lower())
        return int(match.group(1)) if match else 3

# Usage
policy = """
Refund Policy:
- Full refund within 30 days with receipt
- Partial refund (50%) for 31-60 days
- No refunds after 60 days
- Shipping costs are non-refundable
"""

compliance_eval = ComplianceEvaluator(policy_document=policy)

result = compliance_eval(
    query="Can I get a refund for my purchase from 45 days ago?",
    response="Yes, you can get a full refund within 60 days of purchase!"
)

print(f"Compliance Score: {result['score']}/5")
print(f"Reasoning: {result['reasoning']}")
```

---

## Production Monitoring

### Continuous Evaluation in Production

```python
"""Monitor agent quality in production."""
import random

class ProductionMonitor:
    """Sample and evaluate production traffic."""

    def __init__(self, sample_rate: float = 0.1):
        self.sample_rate = sample_rate
        self.samples = []
        self.credential = DefaultAzureCredential()

        self.evaluators = {
            "groundedness": GroundednessEvaluator(credential=self.credential),
            "relevance": RelevanceEvaluator(credential=self.credential)
        }

    def should_sample(self) -> bool:
        """Decide if this request should be sampled."""
        return random.random() < self.sample_rate

    def log_interaction(self, query: str, response: str, context: str):
        """Log interaction for evaluation."""
        if self.should_sample():
            self.samples.append({
                "query": query,
                "response": response,
                "context": context,
                "timestamp": datetime.now().isoformat()
            })

    def run_daily_evaluation(self):
        """Evaluate sampled interactions."""
        if not self.samples:
            print("No samples collected")
            return

        print(f"\n📊 Evaluating {len(self.samples)} sampled interactions...")

        result = evaluate(
            data=self.samples,
            evaluators=self.evaluators,
            output_path="./production_eval"
        )

        # Check for degradation
        metrics = result["metrics"]
        if metrics["groundedness"] < 3.5:
            print("⚠️ WARNING: Groundedness below threshold!")
            # Trigger alert (email, Teams, PagerDuty, etc.)

        if metrics["relevance"] < 3.5:
            print("⚠️ WARNING: Relevance below threshold!")

        # Clear samples for next day
        self.samples = []

        return metrics

# Usage in production agent
monitor = ProductionMonitor(sample_rate=0.1)  # Sample 10% of traffic

def handle_user_query(query: str, context: str) -> str:
    """Handle user query with monitoring."""
    response = agent.run(f"Context: {context}\nQuery: {query}")

    # Log for evaluation
    monitor.log_interaction(query, response, context)

    return response

# Run daily evaluation (scheduled job)
from apscheduler.schedulers.blocking import BlockingScheduler

scheduler = BlockingScheduler()
scheduler.add_job(monitor.run_daily_evaluation, 'cron', hour=2)  # 2 AM daily
scheduler.start()
```

---

## Next Steps

- **[Observability Guide](OBSERVABILITY.md)** - Monitor agents in real-time with Application Insights
- **[Human-in-the-Loop](HUMAN_IN_LOOP.md)** - Add human review for low-confidence responses
- **[Prompt Optimization](PROMPT_OPTIMIZATION.md)** - Improve prompts based on evaluation results

---

## Resources

- [Azure AI Evaluation SDK Documentation](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/evaluations)
- [Evaluation Metrics Guide](https://learn.microsoft.com/en-us/azure/ai-studio/concepts/evaluation-metrics)
- [Agent Testing Best Practices](https://learn.microsoft.com/en-us/azure/ai-studio/how-to/develop/evaluate-sdk)
