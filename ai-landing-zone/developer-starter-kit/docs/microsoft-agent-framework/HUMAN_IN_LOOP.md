# Microsoft Agent Framework - Human-in-the-Loop Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 30-40 minutes  
**Difficulty Level:** ⭐⭐⭐ Advanced

## Overview

**What is Human-in-the-Loop?**  
Human-in-the-loop (HITL) means adding human oversight and intervention to your AI agent workflows. Instead of the agent making all decisions automatically, humans review critical actions, provide feedback, or step in when the agent is uncertain.

**In Simple Terms:**  
Think of it like self-driving cars with a human driver who can take over when needed. The agent handles routine tasks autonomously, but humans review important decisions or handle edge cases the agent can't manage.

**Real-World Example:**

**Without HITL (Fully Automated):**

```
User asks for $50,000 refund → Agent approves → Money refunded →
Discovery: Fraudulent request → Too late!
```

**With HITL (Human Review):**

```
User asks for $50,000 refund → Agent flags as high-risk →
Human reviews → Identifies fraud → Request denied → Money saved
```

**📚 Glossary of Terms:**

- **Human-in-the-Loop (HITL)** - Workflows with human oversight/intervention
- **Confidence Score** - Agent's certainty level (0.0-1.0)
- **Escalation** - Transferring decision to human
- **Approval Workflow** - Human reviews before action
- **Feedback Loop** - Humans improve agent via corrections
- **Active Learning** - Agent learns from human decisions
- **Review Queue** - Pending items awaiting human review

---

## Table of Contents

1. [When to Use HITL](#when-to-use-hitl)
2. [Confidence-Based Escalation](#confidence-based-escalation)
3. [Approval Workflows](#approval-workflows)
4. [Review Patterns](#review-patterns)
5. [Feedback Collection](#feedback-collection)
6. [Production Implementations](#production-implementations)
7. [Best Practices](#best-practices)
8. [Next Steps](#next-steps)

---

## When to Use HITL

**✅ Good Use Cases:**

- **High-Stakes Decisions** - Financial transactions, legal advice, medical guidance
- **Sensitive Content** - HR issues, customer complaints, privacy matters
- **Learning Phase** - New agent where quality isn't proven
- **Edge Cases** - Unusual scenarios outside training data
- **Regulatory Requirements** - Compliance needs human oversight
- **Quality Control** - Random sampling for accuracy checks

**Decision Matrix:**

| Scenario               | Risk Level | Confidence       | Action                     |
| ---------------------- | ---------- | ---------------- | -------------------------- |
| Routine FAQ            | Low        | High (>0.9)      | Fully automated            |
| Product recommendation | Low        | Medium (0.7-0.9) | Automated with logging     |
| Refund < $100          | Medium     | High             | Automated with audit trail |
| Refund > $1000         | High       | Any              | Require human approval     |
| Legal question         | High       | Any              | Human-only (agent assists) |

---

## Confidence-Based Escalation

### Pattern 1: Basic Confidence Threshold

```python
"""Escalate to human when agent confidence is low."""
from agent_framework import Agent, AgentConfig
from azure.identity import DefaultAzureCredential
from typing import Dict, Any
import os

class ConfidenceBasedAgent:
    """Agent that escalates low-confidence responses."""

    def __init__(self, confidence_threshold: float = 0.7):
        self.confidence_threshold = confidence_threshold
        self.credential = DefaultAzureCredential()

        config = AgentConfig(
            name="support-agent",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            deployment="gpt-5.1",
            credential=self.credential,
            instructions="""You are a customer support agent.

Answer questions based on the provided knowledge base.

IMPORTANT: After your response, rate your confidence from 0.0 to 1.0:
- 1.0 = Completely certain, answer is in knowledge base
- 0.7 = Fairly confident, answer is implied by knowledge base
- 0.5 = Uncertain, making educated guess
- 0.0 = No idea, need human help

Format:
[Your answer]

CONFIDENCE: [0.0-1.0]
"""
        )
        self.agent = Agent(config=config)

    def process_query(self, query: str, knowledge_base: str) -> Dict[str, Any]:
        """Process query with confidence-based escalation."""

        prompt = f"""Knowledge Base:
{knowledge_base}

Customer Question: {query}

Provide your answer and confidence score."""

        response = self.agent.run(prompt)

        # Extract confidence score
        confidence = self._extract_confidence(response)
        answer = self._extract_answer(response)

        # Decide if escalation needed
        if confidence < self.confidence_threshold:
            return {
                "status": "escalated",
                "confidence": confidence,
                "answer": answer,
                "message": f"⚠️ Escalated to human (confidence: {confidence:.2f})"
            }
        else:
            return {
                "status": "resolved",
                "confidence": confidence,
                "answer": answer,
                "message": f"✅ Resolved by agent (confidence: {confidence:.2f})"
            }

    def _extract_confidence(self, response: str) -> float:
        """Extract confidence score from response."""
        import re
        match = re.search(r'CONFIDENCE:\s*([\d.]+)', response)
        if match:
            return float(match.group(1))
        return 0.5  # Default to medium confidence

    def _extract_answer(self, response: str) -> str:
        """Extract answer (everything before CONFIDENCE:)."""
        parts = response.split('CONFIDENCE:')
        return parts[0].strip()

# Usage
agent = ConfidenceBasedAgent(confidence_threshold=0.7)

knowledge_base = """
Product Returns:
- Returns accepted within 30 days with receipt
- Shipping costs are non-refundable
- Refund processed within 5-7 business days
"""

# High-confidence query
result1 = agent.process_query(
    "How long does it take to get a refund?",
    knowledge_base
)
print(f"{result1['message']}")
print(f"Answer: {result1['answer']}\n")

# Low-confidence query (not in KB)
result2 = agent.process_query(
    "Can I exchange my item for a different color?",
    knowledge_base
)
print(f"{result2['message']}")
print(f"Answer: {result2['answer']}")
```

**Example Output:**

```
✅ Resolved by agent (confidence: 0.95)
Answer: Refund processed within 5-7 business days after we receive your return.

⚠️ Escalated to human (confidence: 0.45)
Answer: I don't see specific information about exchanges in our return policy.
A customer service representative can help with this request.
```

---

## Approval Workflows

### Pattern 2: Multi-Stage Approval

```python
"""Multi-stage approval workflow with different approvers."""
from enum import Enum
from dataclasses import dataclass
from datetime import datetime
from typing import Optional

class ApprovalStatus(Enum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"

class ApprovalLevel(Enum):
    AUTO = "auto"
    SUPERVISOR = "supervisor"
    MANAGER = "manager"
    EXECUTIVE = "executive"

@dataclass
class ApprovalRequest:
    """Represents an approval request."""
    request_id: str
    amount: float
    description: str
    requester: str
    level: ApprovalLevel
    status: ApprovalStatus = ApprovalStatus.PENDING
    approver: Optional[str] = None
    approved_at: Optional[datetime] = None
    notes: Optional[str] = None

class ApprovalWorkflow:
    """Manage approval workflow with human oversight."""

    def __init__(self):
        self.pending_approvals = []
        self.approved = []
        self.rejected = []

    def determine_approval_level(self, amount: float) -> ApprovalLevel:
        """Determine required approval level based on amount."""
        if amount < 500:
            return ApprovalLevel.AUTO
        elif amount < 5000:
            return ApprovalLevel.SUPERVISOR
        elif amount < 50000:
            return ApprovalLevel.MANAGER
        else:
            return ApprovalLevel.EXECUTIVE

    def submit_request(
        self,
        amount: float,
        description: str,
        requester: str
    ) -> ApprovalRequest:
        """Submit new approval request."""

        level = self.determine_approval_level(amount)

        request = ApprovalRequest(
            request_id=f"REQ-{len(self.pending_approvals) + 1:04d}",
            amount=amount,
            description=description,
            requester=requester,
            level=level
        )

        if level == ApprovalLevel.AUTO:
            # Auto-approve small amounts
            request.status = ApprovalStatus.APPROVED
            request.approver = "system"
            request.approved_at = datetime.now()
            self.approved.append(request)
            print(f"✅ Auto-approved: {request.request_id} (${amount:,.2f})")
        else:
            # Queue for human approval
            self.pending_approvals.append(request)
            print(f"⏸️  Pending approval: {request.request_id} (${amount:,.2f})")
            print(f"   Required level: {level.value}")

        return request

    def get_pending_for_approver(self, approver_level: ApprovalLevel) -> list:
        """Get requests pending approval for specific level."""
        return [r for r in self.pending_approvals if r.level == approver_level]

    def approve_request(
        self,
        request_id: str,
        approver: str,
        notes: str = ""
    ) -> bool:
        """Human approves a request."""

        request = self._find_request(request_id)
        if not request:
            print(f"❌ Request {request_id} not found")
            return False

        request.status = ApprovalStatus.APPROVED
        request.approver = approver
        request.approved_at = datetime.now()
        request.notes = notes

        self.pending_approvals.remove(request)
        self.approved.append(request)

        print(f"✅ Approved: {request_id} by {approver}")
        return True

    def reject_request(
        self,
        request_id: str,
        approver: str,
        reason: str
    ) -> bool:
        """Human rejects a request."""

        request = self._find_request(request_id)
        if not request:
            print(f"❌ Request {request_id} not found")
            return False

        request.status = ApprovalStatus.REJECTED
        request.approver = approver
        request.notes = reason

        self.pending_approvals.remove(request)
        self.rejected.append(request)

        print(f"❌ Rejected: {request_id} by {approver}")
        print(f"   Reason: {reason}")
        return True

    def _find_request(self, request_id: str) -> Optional[ApprovalRequest]:
        """Find request by ID."""
        for r in self.pending_approvals:
            if r.request_id == request_id:
                return r
        return None

    def show_pending(self, approver_level: Optional[ApprovalLevel] = None):
        """Display pending approvals."""
        pending = (self.get_pending_for_approver(approver_level)
                  if approver_level else self.pending_approvals)

        if not pending:
            print("No pending approvals")
            return

        print(f"\n📋 Pending Approvals ({len(pending)}):")
        for req in pending:
            print(f"\n{req.request_id}:")
            print(f"  Amount: ${req.amount:,.2f}")
            print(f"  Description: {req.description}")
            print(f"  Requester: {req.requester}")
            print(f"  Required Level: {req.level.value}")

# Usage
workflow = ApprovalWorkflow()

# Submit various requests
workflow.submit_request(250, "Office supplies", "alice@example.com")
workflow.submit_request(2500, "New laptops (5x)", "bob@example.com")
workflow.submit_request(15000, "Server upgrade", "charlie@example.com")
workflow.submit_request(75000, "Cloud migration", "diana@example.com")

# Show pending for supervisor
workflow.show_pending(ApprovalLevel.SUPERVISOR)

# Supervisor approves laptop purchase
workflow.approve_request("REQ-0002", "supervisor@example.com", "Standard equipment")

# Manager reviews server upgrade
workflow.show_pending(ApprovalLevel.MANAGER)
workflow.approve_request("REQ-0003", "manager@example.com", "Approved per IT roadmap")

# Executive reviews cloud migration
workflow.show_pending(ApprovalLevel.EXECUTIVE)
workflow.reject_request(
    "REQ-0004",
    "executive@example.com",
    "Need detailed ROI analysis before approval"
)
```

---

## Review Patterns

### Pattern 3: Random Sampling for Quality Control

```python
"""Random sampling of agent responses for human review."""
import random
from datetime import datetime

class QualityReview:
    """Sample agent responses for human quality review."""

    def __init__(self, sample_rate: float = 0.1):
        self.sample_rate = sample_rate  # 10% sampling
        self.review_queue = []
        self.reviewed = []

    def process_interaction(
        self,
        query: str,
        response: str,
        metadata: dict
    ) -> dict:
        """Process interaction with optional sampling."""

        result = {
            "query": query,
            "response": response,
            "metadata": metadata,
            "timestamp": datetime.now().isoformat()
        }

        # Decide if this should be reviewed
        if random.random() < self.sample_rate:
            result["needs_review"] = True
            self.review_queue.append(result)
            print(f"📋 Added to review queue (queue size: {len(self.review_queue)})")
        else:
            result["needs_review"] = False

        return result

    def get_next_review(self) -> Optional[dict]:
        """Get next item from review queue."""
        if self.review_queue:
            return self.review_queue[0]
        return None

    def submit_review(
        self,
        item: dict,
        reviewer: str,
        rating: int,
        feedback: str
    ):
        """Human submits review."""

        item["review"] = {
            "reviewer": reviewer,
            "rating": rating,  # 1-5 scale
            "feedback": feedback,
            "reviewed_at": datetime.now().isoformat()
        }

        if item in self.review_queue:
            self.review_queue.remove(item)

        self.reviewed.append(item)

        print(f"✅ Review submitted by {reviewer}")
        print(f"   Rating: {rating}/5")
        print(f"   Feedback: {feedback}")

    def get_review_stats(self) -> dict:
        """Get review statistics."""
        if not self.reviewed:
            return {"message": "No reviews yet"}

        ratings = [r["review"]["rating"] for r in self.reviewed]
        avg_rating = sum(ratings) / len(ratings)

        low_quality = [r for r in self.reviewed if r["review"]["rating"] <= 2]

        return {
            "total_reviewed": len(self.reviewed),
            "average_rating": round(avg_rating, 2),
            "low_quality_count": len(low_quality),
            "low_quality_percentage": round(len(low_quality) / len(self.reviewed) * 100, 1)
        }

# Usage
qa = QualityReview(sample_rate=0.3)  # 30% sampling for demo

# Simulate 10 interactions
for i in range(10):
    qa.process_interaction(
        query=f"Question {i+1}",
        response=f"Agent response {i+1}",
        metadata={"session_id": f"sess_{i}"}
    )

# Human reviews queued items
while qa.review_queue:
    item = qa.get_next_review()

    # Simulate human review
    rating = random.randint(3, 5)
    feedback = "Good" if rating >= 4 else "Needs improvement"

    qa.submit_review(item, "reviewer@example.com", rating, feedback)

# Show stats
stats = qa.get_review_stats()
print(f"\n📊 Review Statistics:")
print(f"   Total reviewed: {stats['total_reviewed']}")
print(f"   Average rating: {stats['average_rating']}/5")
print(f"   Low quality: {stats['low_quality_count']} ({stats['low_quality_percentage']}%)")
```

---

## Feedback Collection

### Pattern 4: Feedback Loop for Agent Improvement

```python
"""Collect human corrections to improve agent."""
from typing import List

class FeedbackCollector:
    """Collect and analyze human feedback."""

    def __init__(self):
        self.feedback_items = []

    def record_correction(
        self,
        query: str,
        agent_response: str,
        human_correction: str,
        category: str,
        severity: str
    ):
        """Record human correction."""

        feedback = {
            "query": query,
            "agent_response": agent_response,
            "human_correction": human_correction,
            "category": category,  # e.g., "factual_error", "tone", "format"
            "severity": severity,  # "low", "medium", "high"
            "timestamp": datetime.now().isoformat()
        }

        self.feedback_items.append(feedback)

        print(f"📝 Feedback recorded:")
        print(f"   Category: {category}")
        print(f"   Severity: {severity}")

    def get_common_issues(self, top_n: int = 5) -> List[dict]:
        """Identify most common correction categories."""
        from collections import Counter

        categories = [f["category"] for f in self.feedback_items]
        common = Counter(categories).most_common(top_n)

        return [{"category": cat, "count": count} for cat, count in common]

    def generate_improvement_report(self) -> str:
        """Generate report for prompt/training improvements."""

        if not self.feedback_items:
            return "No feedback collected yet"

        common_issues = self.get_common_issues()
        high_severity = [f for f in self.feedback_items if f["severity"] == "high"]

        report = f"""
📊 Feedback Analysis Report
Generated: {datetime.now().strftime("%Y-%m-%d %H:%M")}

Total Feedback Items: {len(self.feedback_items)}
High Severity Issues: {len(high_severity)}

Top Issues:
"""
        for i, issue in enumerate(common_issues, 1):
            report += f"{i}. {issue['category']}: {issue['count']} occurrences\n"

        if high_severity:
            report += "\n⚠️ High Severity Examples:\n"
            for item in high_severity[:3]:
                report += f"\nQuery: {item['query']}\n"
                report += f"Agent: {item['agent_response']}\n"
                report += f"Correction: {item['human_correction']}\n"
                report += f"---\n"

        return report

# Usage
collector = FeedbackCollector()

# Record corrections
collector.record_correction(
    query="What's your return policy?",
    agent_response="We accept returns anytime within 60 days.",
    human_correction="We accept returns within 30 days with receipt. 50% refund for 31-60 days.",
    category="factual_error",
    severity="high"
)

collector.record_correction(
    query="Help with my order",
    agent_response="Sure! What's the order number?",
    human_correction="I'd be happy to help with your order! Could you please provide your order number?",
    category="tone",
    severity="low"
)

# Generate improvement report
report = collector.generate_improvement_report()
print(report)
```

---

## Production Implementations

### Full HITL Customer Support System

```python
"""Production-ready HITL customer support system."""

class HITLSupportSystem:
    """Complete HITL customer support implementation."""

    def __init__(self):
        self.agent = self._create_agent()
        self.confidence_threshold = 0.75
        self.high_value_threshold = 1000  # Dollar amount
        self.pending_human_review = []
        self.escalation_queue = []

    def _create_agent(self) -> Agent:
        """Create customer support agent."""
        credential = DefaultAzureCredential()
        config = AgentConfig(
            name="support-agent",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            deployment="gpt-5.1",
            credential=credential,
            instructions="""You are a customer support agent for an e-commerce company.

Use the knowledge base to answer questions accurately.
Be friendly, professional, and concise.

For each response:
1. Provide your answer
2. Rate your confidence (0.0-1.0)
3. Identify if this involves financial transactions or policy changes

Format:
[Answer]
CONFIDENCE: [0.0-1.0]
FINANCIAL: [yes/no]
"""
        )
        return Agent(config=config)

    def handle_query(
        self,
        query: str,
        knowledge_base: str,
        customer_id: str
    ) -> dict:
        """Handle customer query with HITL logic."""

        # Get agent response
        prompt = f"Knowledge Base:\n{knowledge_base}\n\nCustomer: {query}"
        response = self.agent.run(prompt)

        # Parse response
        parsed = self._parse_response(response)

        # Apply HITL rules
        decision = self._apply_hitl_rules(parsed, query, customer_id)

        return decision

    def _parse_response(self, response: str) -> dict:
        """Parse agent response."""
        import re

        # Extract confidence
        conf_match = re.search(r'CONFIDENCE:\s*([\d.]+)', response)
        confidence = float(conf_match.group(1)) if conf_match else 0.5

        # Extract financial flag
        fin_match = re.search(r'FINANCIAL:\s*(yes|no)', response, re.IGNORECASE)
        is_financial = fin_match and fin_match.group(1).lower() == 'yes'

        # Extract answer
        answer = response.split('CONFIDENCE:')[0].strip()

        return {
            "answer": answer,
            "confidence": confidence,
            "is_financial": is_financial
        }

    def _apply_hitl_rules(
        self,
        parsed: dict,
        query: str,
        customer_id: str
    ) -> dict:
        """Apply human-in-the-loop decision rules."""

        # Rule 1: Low confidence → Human review
        if parsed["confidence"] < self.confidence_threshold:
            return self._escalate(
                query,
                parsed["answer"],
                customer_id,
                reason="Low confidence",
                priority="medium"
            )

        # Rule 2: Financial transactions → Human approval
        if parsed["is_financial"]:
            return self._escalate(
                query,
                parsed["answer"],
                customer_id,
                reason="Financial transaction",
                priority="high"
            )

        # Rule 3: High confidence, non-financial → Auto-resolve
        return {
            "status": "resolved",
            "method": "automated",
            "answer": parsed["answer"],
            "confidence": parsed["confidence"]
        }

    def _escalate(
        self,
        query: str,
        suggested_answer: str,
        customer_id: str,
        reason: str,
        priority: str
    ) -> dict:
        """Escalate to human agent."""

        escalation = {
            "query": query,
            "suggested_answer": suggested_answer,
            "customer_id": customer_id,
            "reason": reason,
            "priority": priority,
            "escalated_at": datetime.now().isoformat()
        }

        self.escalation_queue.append(escalation)

        return {
            "status": "escalated",
            "method": "human_review",
            "message": f"Your request has been forwarded to a specialist ({reason})",
            "queue_position": len(self.escalation_queue)
        }

    def get_escalation_queue(self, priority: Optional[str] = None) -> list:
        """Get escalated cases for human agents."""
        if priority:
            return [e for e in self.escalation_queue if e["priority"] == priority]
        return self.escalation_queue

# Usage
system = HITLSupportSystem()

knowledge_base = """
Returns: 30 days with receipt, full refund
Shipping: Free over $50, $5.99 standard, $14.99 express
Payment: Visa, Mastercard, PayPal
"""

# Test various scenarios
scenarios = [
    ("How much is shipping?", "CUST-001"),  # High confidence
    ("Can I get a refund for my damaged item from 45 days ago?", "CUST-002"),  # Low confidence
    ("Please process a $500 refund to my account", "CUST-003"),  # Financial
]

for query, customer_id in scenarios:
    print(f"\nQuery: {query}")
    result = system.handle_query(query, knowledge_base, customer_id)
    print(f"Status: {result['status']}")
    print(f"Method: {result['method']}")

    if result['status'] == 'resolved':
        print(f"Answer: {result['answer']}")
    else:
        print(f"Message: {result['message']}")

# Human agent reviews escalations
print(f"\n🚨 High Priority Escalations:")
high_priority = system.get_escalation_queue(priority="high")
for item in high_priority:
    print(f"\nCustomer: {item['customer_id']}")
    print(f"Query: {item['query']}")
    print(f"Suggested: {item['suggested_answer']}")
    print(f"Reason: {item['reason']}")
```

---

## Best Practices

### 1. Clear Escalation Criteria

**✅ Good:**

```python
# Specific, measurable rules
if confidence < 0.7:
    escalate()
if transaction_amount > 1000:
    require_approval()
if contains_pii():
    human_review()
```

**❌ Bad:**

```python
# Vague, subjective
if "complicated":
    escalate()
```

### 2. Meaningful Confidence Scores

Train agents to provide calibrated confidence:

```python
instructions = """
Rate confidence accurately:
- 1.0: Direct quote from knowledge base
- 0.9: Clear inference from knowledge base
- 0.7: Reasonable interpretation
- 0.5: Educated guess
- 0.3: Uncertain, may be wrong
- 0.0: Completely uncertain
"""
```

### 3. Minimize Human Burden

```python
# Prioritize human review
def prioritize_review_queue(items: list) -> list:
    """Sort by urgency and complexity."""
    return sorted(items, key=lambda x: (
        -x["priority_score"],  # High priority first
        x["estimated_time"],   # Quick items first
        -x["customer_value"]   # VIP customers first
    ))
```

---

## Next Steps

- **[Evaluation Guide](EVALUATION.md)** - Measure agent performance to optimize HITL thresholds
- **[Observability Guide](OBSERVABILITY.md)** - Monitor escalation rates and review patterns
- **[Prompt Optimization](PROMPT_OPTIMIZATION.md)** - Improve prompts to reduce unnecessary escalations

---

## Resources

- [Human-AI Collaboration Patterns](https://learn.microsoft.com/en-us/azure/architecture/guide/ai/)
- [Active Learning Best Practices](https://learn.microsoft.com/en-us/azure/machine-learning/concept-active-learning)
- [Responsible AI Guidelines](https://learn.microsoft.com/en-us/azure/machine-learning/concept-responsible-ai)
