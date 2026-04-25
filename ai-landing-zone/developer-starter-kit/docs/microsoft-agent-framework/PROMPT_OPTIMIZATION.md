# Microsoft Agent Framework - Prompt Optimization Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 25-35 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

## Overview

**What is Prompt Optimization?**  
Prompt optimization means improving the instructions you give to AI agents so they produce better, more reliable results. It's like refining a recipe - small changes to the instructions can dramatically improve the outcome.

**In Simple Terms:**  
The "prompt" is everything you tell the agent about its job, personality, rules, and how to respond. Optimizing means testing different versions and keeping what works best.

**Real-World Example:**

**Before Optimization (Vague):**

```python
instructions = "Help customers"
```

**Result:** Inconsistent responses, sometimes too verbose, sometimes too brief, occasionally off-topic

**After Optimization (Specific):**

```python
instructions = """You are a customer support specialist for TechStore.

Your role:
- Answer questions using the provided knowledge base
- Be friendly but concise (2-3 sentences max)
- If you don't know, say "I don't have that information"
- Never invent product details or prices

Format responses as:
1. Direct answer
2. Helpful next step (if applicable)
"""
```

**Result:** Consistent, accurate, appropriately formatted responses

**📚 Glossary of Terms:**

- **Prompt** - Instructions given to the AI agent
- **System Message** - Agent's persistent role/rules
- **Few-Shot Learning** - Providing examples in the prompt
- **Zero-Shot** - No examples, just instructions
- **Chain-of-Thought** - Asking agent to explain reasoning
- **Temperature** - Randomness in responses (0.0-1.0)
- **Prompt Engineering** - Art of crafting effective prompts

---

## Table of Contents

1. [Prompt Anatomy](#prompt-anatomy)
2. [Basic Optimization Techniques](#basic-optimization-techniques)
3. [Advanced Patterns](#advanced-patterns)
4. [Versioning Strategies](#versioning-strategies)
5. [A/B Testing](#ab-testing)
6. [Measuring Improvement](#measuring-improvement)
7. [Common Mistakes](#common-mistakes)
8. [Next Steps](#next-steps)

---

## Prompt Anatomy

### Components of a Good Prompt

```python
"""Well-structured agent prompt."""

instructions = """
# 1. ROLE & IDENTITY
You are Alex, a senior technical support engineer at CloudCorp.

# 2. CAPABILITIES & KNOWLEDGE
You have expertise in:
- Cloud infrastructure (Azure, AWS, GCP)
- Troubleshooting network issues
- Database performance optimization

You have access to:
- Customer account history
- Knowledge base articles
- Ticket system

# 3. BOUNDARIES & LIMITATIONS
You CANNOT:
- Access customer financial data
- Modify production systems
- Make promises about roadmap features

# 4. BEHAVIOR & TONE
Communication style:
- Professional yet friendly
- Patient and empathetic
- Use technical terms when appropriate, explain when needed

# 5. RESPONSE FORMAT
For each query:
1. Acknowledge the issue
2. Explain the root cause (if known)
3. Provide solution steps
4. Offer to escalate if needed

# 6. EXAMPLES (Few-Shot)
Example 1:
Customer: "My website is down!"
You: "I understand how frustrating that is. Let me check your site status immediately.
[After checking] I see your web app is experiencing high CPU usage. Here's what we'll do:
1. Scale up to the next tier (takes ~2 minutes)
2. Investigate the cause while it's stabilizing
This should restore service quickly. I'll monitor and keep you updated."

# 7. SPECIAL RULES
- If customer is angry, acknowledge feelings first
- For billing questions, transfer to billing team
- If issue is critical (production down), escalate priority
"""
```

---

## Basic Optimization Techniques

### Technique 1: Be Specific, Not Vague

**❌ Vague:**

```python
instructions = "You are helpful. Answer questions."
```

**✅ Specific:**

```python
instructions = """You answer questions about our SaaS product pricing.

Use these rules:
- Free tier: $0, 5 users, 1GB storage
- Pro tier: $29/month, 25 users, 50GB storage
- Enterprise tier: Custom pricing, unlimited users, unlimited storage

If asked about features not listed, say "I don't have information about that feature."
"""
```

### Technique 2: Use Examples (Few-Shot Learning)

**Zero-Shot (No Examples):**

```python
instructions = "Extract customer sentiment from messages."
```

**Few-Shot (With Examples):**

```python
instructions = """Extract customer sentiment from messages.

Examples:

Input: "Your product is amazing! Solved my problem instantly."
Sentiment: Positive
Reason: Enthusiastic language, problem solved

Input: "The app crashes every time I try to export data."
Sentiment: Negative
Reason: Critical functionality broken

Input: "I updated to version 2.0 today."
Sentiment: Neutral
Reason: Factual statement, no emotion

Now analyze the customer's message:
"""
```

### Technique 3: Define Output Format

**Unstructured:**

```python
instructions = "Analyze the email and tell me what's important."
```

**Structured:**

```python
instructions = """Analyze customer emails and extract key information.

Output format (JSON):
{
  "summary": "One sentence summary",
  "priority": "low|medium|high|urgent",
  "category": "billing|technical|feature_request|complaint",
  "action_required": "yes|no",
  "deadline": "YYYY-MM-DD or null"
}

Example:
Input: "We need to migrate 10,000 users by December 15th. This is critical."
Output:
{
  "summary": "Urgent migration request for 10,000 users",
  "priority": "urgent",
  "category": "technical",
  "action_required": "yes",
  "deadline": "2025-12-15"
}
"""
```

### Technique 4: Chain-of-Thought Prompting

Ask the agent to explain its reasoning:

```python
instructions = """You help diagnose technical issues.

For each problem:
1. Restate the issue in your own words
2. List possible causes
3. Eliminate unlikely causes (explain why)
4. Provide most likely cause
5. Suggest solution

Think step-by-step and show your reasoning.
"""
```

---

## Advanced Patterns

### Pattern 1: Constrained Creativity

Give freedom within boundaries:

```python
instructions = """You write product descriptions for an e-commerce site.

Requirements:
- Length: 50-75 words (be concise)
- Tone: Enthusiastic but professional
- Include: 3 key features, 1 benefit
- Avoid: Superlatives ("best", "perfect"), clichés, exclamation marks

Structure:
1. Opening hook (10-15 words)
2. Feature list (30-40 words)
3. Closing benefit (10-15 words)

Example:
"Introducing the CloudMate Pro, designed for remote teams.
Features wireless charging, 18-hour battery life, and noise-canceling microphones for crystal-clear calls.
The ergonomic design reduces fatigue during long video conferences.
Stay productive wherever you work, without compromising on audio quality."
"""
```

### Pattern 2: Conditional Logic

Handle different scenarios:

```python
instructions = """You route customer questions to the right team.

Routing rules:

IF question is about:
- Billing, invoices, payments → Route to "Billing Team"
- Technical errors, bugs, outages → Route to "Engineering Support"
- Feature requests, product ideas → Route to "Product Team"
- Account access, password resets → Route to "Security Team"
- General questions, how-to guides → Answer directly

Response format when routing:
"I'm transferring you to [TEAM NAME]. They'll assist you with [BRIEF REASON]."

Response format when answering directly:
[Provide helpful answer in 2-3 sentences]
"""
```

### Pattern 3: Iterative Refinement

Ask agent to review its own work:

```python
instructions = """You write technical documentation.

Process:
1. Write initial draft
2. Review for clarity (Can a beginner understand this?)
3. Review for accuracy (Are all statements correct?)
4. Review for completeness (Are there gaps?)
5. Provide final version with improvements noted

Mark improvements like this:
[IMPROVED: clearer explanation]
[ADDED: missing prerequisite step]
[FIXED: incorrect command syntax]
"""
```

---

## Versioning Strategies

### Track Prompt Versions

```python
"""Versioned prompt system."""
from dataclasses import dataclass
from datetime import datetime
from typing import Dict

@dataclass
class PromptVersion:
    """Represents a prompt version."""
    version: str
    instructions: str
    created_at: datetime
    created_by: str
    changes: str
    metrics: Dict[str, float] = None

class PromptManager:
    """Manage prompt versions."""

    def __init__(self):
        self.versions = {}
        self.current_version = None

    def add_version(
        self,
        version: str,
        instructions: str,
        created_by: str,
        changes: str
    ) -> PromptVersion:
        """Add new prompt version."""

        prompt = PromptVersion(
            version=version,
            instructions=instructions,
            created_at=datetime.now(),
            created_by=created_by,
            changes=changes
        )

        self.versions[version] = prompt
        print(f"✅ Added prompt version {version}")
        return prompt

    def set_current(self, version: str):
        """Set active prompt version."""
        if version not in self.versions:
            raise ValueError(f"Version {version} not found")

        self.current_version = version
        print(f"🎯 Current version: {version}")

    def get_current(self) -> PromptVersion:
        """Get current prompt."""
        return self.versions[self.current_version]

    def compare_versions(self, v1: str, v2: str):
        """Compare two versions."""
        import difflib

        prompt1 = self.versions[v1].instructions
        prompt2 = self.versions[v2].instructions

        diff = difflib.unified_diff(
            prompt1.splitlines(keepends=True),
            prompt2.splitlines(keepends=True),
            fromfile=f"Version {v1}",
            tofile=f"Version {v2}"
        )

        print(f"\n📊 Comparing {v1} vs {v2}:")
        print(''.join(diff))

    def show_history(self):
        """Show version history."""
        print("\n📜 Prompt Version History:")
        for version, prompt in sorted(self.versions.items()):
            print(f"\n{version} ({prompt.created_at.strftime('%Y-%m-%d')})")
            print(f"  By: {prompt.created_by}")
            print(f"  Changes: {prompt.changes}")
            if prompt.metrics:
                print(f"  Metrics: {prompt.metrics}")

# Usage
manager = PromptManager()

# Version 1.0 - Initial
manager.add_version(
    version="1.0",
    instructions="You are a helpful customer support agent.",
    created_by="alice@example.com",
    changes="Initial version"
)

# Version 1.1 - Add specificity
manager.add_version(
    version="1.1",
    instructions="""You are a customer support agent for TechStore.

Answer questions about:
- Product features and pricing
- Shipping and returns
- Order status

Use the knowledge base. Be concise (2-3 sentences).
""",
    created_by="bob@example.com",
    changes="Added specific role, scope, and response length guidance"
)

# Version 1.2 - Add examples
manager.add_version(
    version="1.2",
    instructions="""You are a customer support agent for TechStore.

Answer questions about:
- Product features and pricing
- Shipping and returns
- Order status

Use the knowledge base. Be concise (2-3 sentences).

Example:
Q: "How much is shipping?"
A: "Shipping is free on orders over $50. For orders under $50, standard shipping is $5.99 and arrives in 5-7 business days."
""",
    created_by="charlie@example.com",
    changes="Added few-shot example for better response formatting"
)

manager.set_current("1.2")
manager.show_history()
```

---

## A/B Testing

### Test Prompt Variations

```python
"""A/B test different prompts."""
import random
from typing import List

class PromptABTest:
    """A/B test prompt variations."""

    def __init__(self, variant_a: str, variant_b: str):
        self.variant_a = variant_a
        self.variant_b = variant_b
        self.results_a = []
        self.results_b = []

    def get_variant(self) -> tuple[str, str]:
        """Randomly assign variant."""
        if random.random() < 0.5:
            return ("A", self.variant_a)
        else:
            return ("B", self.variant_b)

    def record_result(self, variant: str, metrics: dict):
        """Record test result."""
        if variant == "A":
            self.results_a.append(metrics)
        else:
            self.results_b.append(metrics)

    def analyze(self) -> dict:
        """Analyze test results."""
        if not self.results_a or not self.results_b:
            return {"error": "Insufficient data"}

        # Calculate averages
        avg_a = self._average_metrics(self.results_a)
        avg_b = self._average_metrics(self.results_b)

        # Determine winner
        winner = "A" if avg_a["score"] > avg_b["score"] else "B"
        improvement = abs(avg_a["score"] - avg_b["score"]) / min(avg_a["score"], avg_b["score"]) * 100

        return {
            "variant_a": {
                "samples": len(self.results_a),
                "avg_score": round(avg_a["score"], 2),
                "avg_response_time": round(avg_a["response_time"], 2)
            },
            "variant_b": {
                "samples": len(self.results_b),
                "avg_score": round(avg_b["score"], 2),
                "avg_response_time": round(avg_b["response_time"], 2)
            },
            "winner": winner,
            "improvement": round(improvement, 1)
        }

    def _average_metrics(self, results: List[dict]) -> dict:
        """Calculate average metrics."""
        scores = [r["score"] for r in results]
        times = [r["response_time"] for r in results]

        return {
            "score": sum(scores) / len(scores),
            "response_time": sum(times) / len(times)
        }

# Usage
variant_a = "You are a helpful assistant."
variant_b = "You are a customer support expert. Be concise and accurate."

test = PromptABTest(variant_a, variant_b)

# Simulate test with 50 interactions
for i in range(50):
    variant, prompt = test.get_variant()

    # Simulate interaction (in production, use real agent)
    # Variant B tends to perform better in this simulation
    score = random.uniform(3.5, 5.0) if variant == "B" else random.uniform(3.0, 4.5)
    response_time = random.uniform(1.5, 3.0)

    test.record_result(variant, {
        "score": score,
        "response_time": response_time
    })

# Analyze results
results = test.analyze()
print(f"\n📊 A/B Test Results:")
print(f"Variant A: {results['variant_a']}")
print(f"Variant B: {results['variant_b']}")
print(f"Winner: Variant {results['winner']}")
print(f"Improvement: {results['improvement']}%")
```

---

## Measuring Improvement

### Before/After Comparison

```python
"""Measure prompt improvement."""
from azure.ai.evaluation import evaluate, RelevanceEvaluator, CoherenceEvaluator
from azure.identity import DefaultAzureCredential

def evaluate_prompt(prompt: str, test_data: list) -> dict:
    """Evaluate prompt with test dataset."""

    credential = DefaultAzureCredential()

    # Run evaluation
    result = evaluate(
        data=test_data,
        evaluators={
            "relevance": RelevanceEvaluator(credential=credential),
            "coherence": CoherenceEvaluator(credential=credential)
        },
        # ... configuration
    )

    return result["metrics"]

# Test dataset
test_data = [
    {"query": "What's your return policy?", "context": "..."},
    {"query": "How long is shipping?", "context": "..."},
    # ... more examples
]

# Baseline prompt
prompt_v1 = "You are a support agent."
metrics_v1 = evaluate_prompt(prompt_v1, test_data)

# Optimized prompt
prompt_v2 = """You are a customer support agent.

Use knowledge base to answer accurately.
Be concise (2-3 sentences).
If unsure, say "I don't have that information."
"""
metrics_v2 = evaluate_prompt(prompt_v2, test_data)

# Compare
print(f"\n📊 Prompt Optimization Results:")
print(f"\nVersion 1.0:")
print(f"  Relevance: {metrics_v1['relevance']:.2f}")
print(f"  Coherence: {metrics_v1['coherence']:.2f}")

print(f"\nVersion 2.0:")
print(f"  Relevance: {metrics_v2['relevance']:.2f}")
print(f"  Coherence: {metrics_v2['coherence']:.2f}")

improvement_relevance = (metrics_v2['relevance'] - metrics_v1['relevance']) / metrics_v1['relevance'] * 100
improvement_coherence = (metrics_v2['coherence'] - metrics_v1['coherence']) / metrics_v1['coherence'] * 100

print(f"\nImprovement:")
print(f"  Relevance: +{improvement_relevance:.1f}%")
print(f"  Coherence: +{improvement_coherence:.1f}%")
```

---

## Common Mistakes

### Mistake 1: Too Long, Information Overload

**❌ Bad (3000+ words):**

```python
instructions = """You are an expert in every field of human knowledge...
[3000 words of instructions]
...and you should also consider the historical context...
"""
```

**✅ Good (Focused):**

```python
instructions = """You answer questions about cloud pricing.

Focus areas:
- Azure, AWS, GCP pricing models
- Cost optimization strategies
- Reserved vs on-demand pricing

Response format:
1. Direct answer (1-2 sentences)
2. Cost comparison if applicable
3. Recommendation

Keep responses under 100 words.
"""
```

### Mistake 2: Contradictory Instructions

**❌ Bad:**

```python
instructions = """Be extremely detailed and thorough.
Also, be very concise.
Explain everything in depth.
Keep responses short.
"""
```

**✅ Good:**

```python
instructions = """Be concise but complete.

- Answer in 2-3 sentences
- Include essential details only
- Offer to elaborate if customer asks
"""
```

### Mistake 3: No Examples for Complex Tasks

**❌ Bad:**

```python
instructions = "Extract structured data from emails."
```

**✅ Good:**

```python
instructions = """Extract structured data from emails.

Example input:
"Hi, I'd like to schedule a meeting on Dec 15th at 2pm to discuss the Q4 budget. Please confirm."

Example output:
{
  "type": "meeting_request",
  "date": "2025-12-15",
  "time": "14:00",
  "topic": "Q4 budget",
  "action_required": "confirmation"
}
"""
```

---

## Next Steps

- **[Evaluation Guide](EVALUATION.md)** - Measure prompt performance with metrics
- **[Observability Guide](OBSERVABILITY.md)** - Monitor prompt effectiveness in production
- **[Function Calling](FUNCTION_CALLING.md)** - Combine optimized prompts with tools

---

## Resources

- [Prompt Engineering Guide](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/prompt-engineering)
- [Azure OpenAI Best Practices](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/system-message)
- [Chain-of-Thought Prompting](https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/advanced-prompt-engineering)
