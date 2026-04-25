# Multi-Agent Orchestration Sample

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Setup Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐⭐ Advanced

## 📚 Glossary of Terms

Understanding these key concepts will help you work with multi-agent orchestration effectively:

- **Agent**: An autonomous AI component with specific capabilities (e.g., research, writing, analysis) that can be combined with other agents to solve complex problems.
- **Orchestration**: The coordination and management of multiple agents working together, controlling their execution order, communication, and data flow.
- **Sequential Pattern**: Agents execute one after another in a predefined order, where each agent's output becomes the next agent's input (like an assembly line).
- **Concurrent Pattern**: Multiple agents execute simultaneously in parallel, processing independent tasks at the same time to improve performance.
- **Group Chat**: Multiple agents communicate in a shared conversation space, enabling dynamic collaboration and back-and-forth discussions to reach consensus.
- **Handoff**: The process of transferring control from one agent to another based on conditions (e.g., task completion, expertise needed, error handling).
- **Agent State**: The current data and context maintained by an agent during execution, including conversation history, variables, and intermediate results.
- **Coordinator Agent**: A specialized agent responsible for managing other agents, making routing decisions, and orchestrating the overall workflow.

## What is Multi-Agent Orchestration?

Multi-Agent Orchestration is a powerful pattern for building complex AI applications by coordinating multiple specialized agents working together. Instead of relying on a single large AI model to handle every task, you create a team of focused agents—each expert in a specific domain—and orchestrate their collaboration to solve sophisticated problems.

**In Simple Terms:** Think of multi-agent orchestration like managing a team of specialists. Instead of asking one person to be an expert in research, writing, analysis, and coding, you assemble a team where each member excels in their specific area. The orchestrator acts as the project manager, coordinating who works on what, when they work, and how they share information.

This sample demonstrates four fundamental orchestration patterns using Microsoft Agent Framework:

1. **Sequential Orchestration**: Agents execute in a predefined order (Agent A → Agent B → Agent C)
2. **Concurrent Orchestration**: Agents run in parallel for independent tasks (Agent A, B, C all run simultaneously)
3. **Group Chat**: Agents collaborate dynamically in shared conversations
4. **Conditional Handoff**: Agents transfer control based on runtime conditions

## Why Use Multi-Agent Orchestration?

**Benefits of Multi-Agent Systems:**

✅ **Specialization**: Each agent focuses on one task, improving accuracy and reliability  
✅ **Scalability**: Add new capabilities by adding new agents without rewriting existing code  
✅ **Maintainability**: Update or replace individual agents without affecting the entire system  
✅ **Performance**: Concurrent patterns enable parallel processing for faster results  
✅ **Flexibility**: Dynamic routing and handoffs adapt to different scenarios at runtime  
✅ **Debugging**: Isolate issues to specific agents rather than monolithic systems

**When to Use Each Pattern:**

| Pattern        | Use Case                                     | Example                                                     |
| -------------- | -------------------------------------------- | ----------------------------------------------------------- |
| **Sequential** | Linear workflows with dependencies           | Research → Analysis → Report Generation                     |
| **Concurrent** | Independent tasks that can run in parallel   | Translate to 5 languages simultaneously                     |
| **Group Chat** | Collaborative problem-solving                | Product planning with design, engineering, marketing agents |
| **Handoff**    | Conditional routing based on content/context | Customer support: Basic → Escalation → Specialist           |

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Quick Start](#quick-start)
3. [Project Structure](#project-structure)
4. [Orchestration Patterns Explained](#orchestration-patterns-explained)
5. [Agent Implementations](#agent-implementations)
6. [Configuration](#configuration)
7. [Running Examples](#running-examples)
8. [Advanced Use Cases](#advanced-use-cases)
9. [Testing](#testing)
10. [Troubleshooting](#troubleshooting)
11. [Next Steps](#next-steps)

## Prerequisites

Before getting started, ensure you have:

- **Azure AI Foundry Project**: Deployed via AI Landing Zone infrastructure
- **Python 3.11 or higher**: [Download Python](https://www.python.org/downloads/)
- **Microsoft Agent Framework**: Installed with `pip install agent-framework-azure-ai --pre`
- **Azure CLI**: [Install Azure CLI](https://docs.microsoft.com/cli/azure/install-azure-cli)
- **Git**: [Install Git](https://git-scm.com/downloads)
- **Environment Variables**: Azure AI Foundry endpoint and deployment name

## Quick Start

Get up and running with multi-agent orchestration in 4 steps (15 minutes):

### Step 1: Install Dependencies

```bash
# Navigate to the sample directory
cd ai-landing-zone/developer-starter-kit/samples/multi-agent-orchestration

# Install required packages
pip install -r requirements.txt
```

✅ **Success Check**: Run `pip list | grep agent-framework` to verify installation

### Step 2: Configure Environment

```bash
# Copy the example environment file
cp .env.example .env

# Edit .env with your Azure AI Foundry details
# Required: AZURE_AI_FOUNDRY_ENDPOINT, AZURE_AI_FOUNDRY_DEPLOYMENT
```

💡 **Behind the scenes**: The configuration loads your Azure AI Foundry connection details and model preferences

### Step 3: Run Your First Multi-Agent Example

```bash
# Run sequential orchestration example (simplest pattern)
python examples/sequential_example.py
```

**Expected Output:**

```
🔄 Sequential Orchestration: Content Creation Pipeline
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Step 1: Research Agent
✅ Gathered 5 key points about AI trends

Step 2: Writing Agent
✅ Created 300-word article draft

Step 3: Editor Agent
✅ Reviewed and polished final article

📊 Results:
Total execution time: 8.2 seconds
Final article: [Your generated content]
```

### Step 4: Explore Other Patterns

```bash
# Try concurrent orchestration (parallel execution)
python examples/concurrent_example.py

# Try group chat orchestration (collaborative agents)
python examples/group_chat_example.py

# Try handoff orchestration (conditional routing)
python examples/handoff_example.py
```

✅ **You're ready!** You've successfully run multi-agent orchestration patterns.

## Project Structure

```
multi-agent-orchestration/
├── README.md                          # This comprehensive guide
├── requirements.txt                   # Python dependencies
├── .env.example                       # Environment configuration template
│
├── agents/                            # Specialized agent implementations
│   ├── __init__.py                   # Package exports
│   ├── research_agent.py             # Gathers information from sources
│   ├── writing_agent.py              # Creates content from research
│   ├── editor_agent.py               # Reviews and polishes content
│   ├── translator_agent.py           # Translates to multiple languages
│   ├── customer_support_agent.py     # Handles customer inquiries
│   └── escalation_agent.py           # Manages complex support issues
│
├── orchestrators/                     # Orchestration pattern implementations
│   ├── __init__.py                   # Package exports
│   ├── sequential_orchestrator.py    # Linear agent execution (A→B→C)
│   ├── concurrent_orchestrator.py    # Parallel agent execution (A,B,C)
│   ├── group_chat_orchestrator.py    # Collaborative agent discussions
│   └── handoff_orchestrator.py       # Conditional agent routing
│
├── examples/                          # Complete runnable examples
│   ├── sequential_example.py         # Content creation pipeline
│   ├── concurrent_example.py         # Multi-language translation
│   ├── group_chat_example.py         # Product planning collaboration
│   └── handoff_example.py            # Customer support routing
│
└── tests/                             # Unit test suite
    ├── conftest.py                    # Pytest fixtures
    ├── test_agents.py                 # Agent unit tests
    ├── test_orchestrators.py         # Orchestrator tests
    └── test_examples.py               # End-to-end example tests
```

## Orchestration Patterns Explained

### 1. Sequential Orchestration

**What it is:** Agents execute one after another in a predefined order, with each agent's output becoming the next agent's input.

**How it works:**

```
Input → Agent A → Agent B → Agent C → Final Output
```

**Real-World Example: Content Creation Pipeline**

```python
from orchestrators.sequential_orchestrator import SequentialOrchestrator
from agents.research_agent import ResearchAgent
from agents.writing_agent import WritingAgent
from agents.editor_agent import EditorAgent

# Create orchestrator with 3 agents in sequence
orchestrator = SequentialOrchestrator(agents=[
    ResearchAgent(name="researcher"),
    WritingAgent(name="writer"),
    EditorAgent(name="editor")
])

# Execute pipeline
result = await orchestrator.run(
    input_data={"topic": "The Future of AI in Healthcare"}
)

# Output: Polished article based on research → writing → editing pipeline
print(result.final_output)
```

**Key Characteristics:**

- ✅ Simple to understand and debug
- ✅ Predictable execution flow
- ✅ Each agent builds on previous results
- ⚠️ Total time = sum of all agent times (no parallelization)
- ⚠️ Pipeline stops if any agent fails (unless error handling added)

**Best For:**

- Linear workflows with clear dependencies (research → analysis → report)
- Document processing pipelines (extract → transform → validate)
- Multi-stage validation (syntax → logic → security checks)

### 2. Concurrent Orchestration

**What it is:** Multiple agents execute simultaneously in parallel, processing independent tasks to improve overall performance.

**How it works:**

```
       ┌─ Agent A ─┐
Input ─┼─ Agent B ─┼─ Combine Results → Final Output
       └─ Agent C ─┘
```

**Real-World Example: Multi-Language Translation**

```python
from orchestrators.concurrent_orchestrator import ConcurrentOrchestrator
from agents.translator_agent import TranslatorAgent

# Create orchestrator with 5 translators running in parallel
orchestrator = ConcurrentOrchestrator(agents=[
    TranslatorAgent(name="spanish_translator", target_language="Spanish"),
    TranslatorAgent(name="french_translator", target_language="French"),
    TranslatorAgent(name="german_translator", target_language="German"),
    TranslatorAgent(name="japanese_translator", target_language="Japanese"),
    TranslatorAgent(name="chinese_translator", target_language="Chinese")
])

# Execute all translations simultaneously
result = await orchestrator.run(
    input_data={"text": "Welcome to our platform!"}
)

# Output: 5 translations completed in parallel (faster than sequential)
print(result.translations)  # Dict with all 5 languages
```

**Key Characteristics:**

- ✅ Significantly faster than sequential for independent tasks
- ✅ Efficient resource utilization (parallel processing)
- ✅ One agent's failure doesn't block others
- ⚠️ Requires tasks to be independent (no inter-agent dependencies)
- ⚠️ May consume more API quota simultaneously

**Best For:**

- Independent data processing (analyze multiple documents)
- Parallel API calls (fetch data from multiple sources)
- Batch operations (process multiple customer requests)
- Multi-language content generation

### 3. Group Chat Orchestration

**What it is:** Multiple agents communicate in a shared conversation space, enabling dynamic collaboration and iterative problem-solving.

**How it works:**

```
Agent A ↔ Agent B
   ↕         ↕
Agent C ↔ Agent D

(Agents communicate back-and-forth until consensus or termination condition)
```

**Real-World Example: Product Planning Collaboration**

```python
from orchestrators.group_chat_orchestrator import GroupChatOrchestrator
from agents.design_agent import DesignAgent
from agents.engineering_agent import EngineeringAgent
from agents.marketing_agent import MarketingAgent

# Create group chat with 3 specialized agents
orchestrator = GroupChatOrchestrator(
    agents=[
        DesignAgent(name="design_lead"),
        EngineeringAgent(name="tech_lead"),
        MarketingAgent(name="marketing_lead")
    ],
    max_rounds=10,  # Maximum conversation rounds
    termination_condition="consensus_reached"
)

# Start collaborative discussion
result = await orchestrator.run(
    input_data={"task": "Plan new mobile app feature for user authentication"}
)

# Output: Conversation transcript with each agent's contributions
print(result.conversation_history)
print(result.final_decision)
```

**Key Characteristics:**

- ✅ Enables dynamic, iterative collaboration
- ✅ Agents can challenge and refine each other's ideas
- ✅ Produces well-rounded solutions through diverse perspectives
- ⚠️ Requires clear termination conditions (avoid infinite loops)
- ⚠️ Can consume more tokens due to extended conversations
- ⚠️ More complex to debug than linear patterns

**Best For:**

- Collaborative decision-making (product planning, strategy)
- Debate and consensus-building (policy recommendations)
- Iterative refinement (code review with multiple experts)
- Complex problem-solving requiring multiple perspectives

### 4. Handoff Orchestration

**What it is:** Agents transfer control to each other based on runtime conditions, enabling dynamic routing and specialized handling.

**How it works:**

```
Input → Agent A → [Condition Check] → Agent B (if condition 1)
                                    → Agent C (if condition 2)
                                    → Agent D (if condition 3)
```

**Real-World Example: Customer Support Routing**

```python
from orchestrators.handoff_orchestrator import HandoffOrchestrator
from agents.customer_support_agent import CustomerSupportAgent
from agents.escalation_agent import EscalationAgent
from agents.specialist_agent import SpecialistAgent

# Define handoff rules
handoff_rules = {
    "basic_query": CustomerSupportAgent(name="basic_support"),
    "needs_escalation": EscalationAgent(name="escalation"),
    "technical_specialist": SpecialistAgent(name="tech_specialist")
}

# Create orchestrator with conditional routing
orchestrator = HandoffOrchestrator(
    agents=handoff_rules,
    routing_logic=lambda context: classify_query_type(context)
)

# Route to appropriate agent based on query type
result = await orchestrator.run(
    input_data={"query": "My payment failed and I need a refund"}
)

# Output: Query handled by escalation agent (detected financial issue)
print(f"Handled by: {result.agent_name}")
print(f"Resolution: {result.response}")
```

**Key Characteristics:**

- ✅ Intelligent routing to the right specialist agent
- ✅ Graceful escalation for complex scenarios
- ✅ Efficient resource use (only invoke necessary agents)
- ⚠️ Requires robust routing logic (classify queries correctly)
- ⚠️ Handoff decisions can be complex to implement
- ⚠️ Need fallback handling for unmatched conditions

**Best For:**

- Customer support tier systems (basic → escalation → specialist)
- Content moderation (filter → human review → legal review)
- Error handling and recovery (retry → fallback → manual intervention)
- Adaptive workflows (routing based on user intent, data type, or complexity)

## Agent Implementations

### Research Agent

**Purpose:** Gathers information from various sources (web search, documents, databases) and synthesizes findings.

**Capabilities:**

- Web search integration (optional with MCP)
- Document summarization
- Fact extraction and verification
- Source citation

**Example Usage:**

```python
from agents.research_agent import ResearchAgent

researcher = ResearchAgent(
    name="market_researcher",
    sources=["web", "documents"],
    max_results=10
)

research = await researcher.run(
    query="Latest trends in cloud computing for 2025"
)

print(research.findings)  # List of key points with sources
```

### Writing Agent

**Purpose:** Creates content based on research, data, or prompts with consistent style and tone.

**Capabilities:**

- Article/blog post generation
- Technical documentation writing
- Email and message composition
- Content formatting (markdown, HTML)

**Example Usage:**

```python
from agents.writing_agent import WritingAgent

writer = WritingAgent(
    name="technical_writer",
    style="professional",
    tone="informative",
    max_words=500
)

article = await writer.run(
    research_data=research.findings,
    requirements="Create blog post about cloud computing trends"
)

print(article.content)
```

### Editor Agent

**Purpose:** Reviews and polishes content for grammar, clarity, style, and accuracy.

**Capabilities:**

- Grammar and spelling correction
- Style consistency checks
- Fact verification against sources
- Readability improvements

**Example Usage:**

```python
from agents.editor_agent import EditorAgent

editor = EditorAgent(
    name="senior_editor",
    check_grammar=True,
    verify_facts=True,
    target_audience="technical professionals"
)

polished = await editor.run(
    draft_content=article.content,
    original_sources=research.findings
)

print(polished.final_content)
print(polished.suggested_improvements)
```

### Translator Agent

**Purpose:** Translates content to specified target languages while preserving meaning and context.

**Capabilities:**

- Multi-language support (50+ languages)
- Context-aware translation
- Technical term handling
- Cultural adaptation

**Example Usage:**

```python
from agents.translator_agent import TranslatorAgent

translator = TranslatorAgent(
    name="spanish_translator",
    target_language="Spanish",
    preserve_formatting=True
)

translated = await translator.run(
    text=polished.final_content,
    context="Technical blog post for developers"
)

print(translated.translated_text)
```

### Customer Support Agent

**Purpose:** Handles basic customer inquiries with predefined knowledge and escalation logic.

**Capabilities:**

- FAQ answering
- Order status lookup
- Basic troubleshooting
- Escalation detection

**Example Usage:**

```python
from agents.customer_support_agent import CustomerSupportAgent

support = CustomerSupportAgent(
    name="basic_support",
    knowledge_base="customer_faqs.json",
    escalation_keywords=["refund", "legal", "manager"]
)

response = await support.run(
    query="How do I reset my password?",
    customer_context={"account_id": "12345"}
)

if response.needs_escalation:
    print(f"Escalating to: {response.escalation_reason}")
else:
    print(response.answer)
```

### Escalation Agent

**Purpose:** Handles complex customer issues requiring specialized knowledge or human intervention.

**Capabilities:**

- Detailed issue analysis
- Policy interpretation
- Refund/compensation decisions (within limits)
- Human handoff coordination

**Example Usage:**

```python
from agents.escalation_agent import EscalationAgent

escalation = EscalationAgent(
    name="escalation_specialist",
    authorization_level="tier_2",
    max_refund_amount=100.00
)

resolution = await escalation.run(
    issue=response.escalated_issue,
    customer_history={"previous_issues": 2, "account_age_days": 365}
)

print(resolution.action_taken)
print(resolution.customer_message)
```

## Configuration

### Environment Variables (.env)

```bash
# Required: Azure AI Foundry Connection
AZURE_AI_FOUNDRY_ENDPOINT=https://your-project.services.ai.azure.com
AZURE_AI_FOUNDRY_DEPLOYMENT=gpt-5-1  # Or gpt-4o, gpt-5, etc.

# Optional: Application Insights (for telemetry)
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=...

# Optional: Agent Configuration
MAX_CONCURRENT_AGENTS=5              # Maximum parallel agents
AGENT_TIMEOUT_SECONDS=30             # Timeout per agent
ENABLE_AGENT_LOGGING=true            # Detailed logging

# Optional: Orchestration Settings
MAX_GROUP_CHAT_ROUNDS=10             # Group chat round limit
HANDOFF_CONFIDENCE_THRESHOLD=0.8     # Handoff routing confidence
RETRY_FAILED_AGENTS=true             # Retry on agent failure
```

### Agent Configuration (agents/config.py)

```python
from dataclasses import dataclass
from typing import Optional

@dataclass
class AgentConfig:
    """Configuration for individual agents."""

    name: str
    role: str
    max_tokens: int = 1000
    temperature: float = 0.7
    timeout_seconds: int = 30
    retry_attempts: int = 3
    enable_logging: bool = True
```

### Orchestrator Configuration (orchestrators/config.py)

```python
from dataclasses import dataclass
from typing import List, Optional

@dataclass
class OrchestratorConfig:
    """Configuration for orchestrators."""

    pattern: str  # "sequential", "concurrent", "group_chat", "handoff"
    max_concurrent_agents: int = 5
    timeout_seconds: int = 60
    enable_progress_tracking: bool = True
    save_execution_history: bool = True
    error_handling_strategy: str = "continue"  # "continue", "stop", "retry"
```

## Running Examples

### Example 1: Content Creation Pipeline (Sequential)

**Scenario:** Create a blog post by coordinating research, writing, and editing agents in sequence.

```bash
python examples/sequential_example.py
```

**What it does:**

1. **Research Agent**: Gathers 5 key points about AI trends from sources
2. **Writing Agent**: Creates 500-word draft article based on research
3. **Editor Agent**: Reviews, corrects grammar, and polishes the final article

**Expected Output:**

```
🔄 Sequential Orchestration: Content Creation Pipeline
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Step 1/3: Research Agent
Query: "The Future of AI in Healthcare"
✅ Gathered 5 key points in 2.3 seconds

Step 2/3: Writing Agent
✅ Created 487-word draft in 3.1 seconds

Step 3/3: Editor Agent
✅ Polished final article in 1.8 seconds
📝 Grammar corrections: 3
📝 Style improvements: 7

📊 Pipeline Results:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Total execution time: 7.2 seconds
Pipeline efficiency: Sequential (no parallelization)
Final article length: 502 words

[Final article content displayed]
```

### Example 2: Multi-Language Translation (Concurrent)

**Scenario:** Translate a product description to 5 languages simultaneously.

```bash
python examples/concurrent_example.py
```

**What it does:**

1. **5 Translator Agents**: Run in parallel (Spanish, French, German, Japanese, Chinese)
2. **Result Aggregation**: Combine all translations into single output

**Expected Output:**

```
⚡ Concurrent Orchestration: Multi-Language Translation
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Original Text: "Welcome to our platform!"

🌍 Translating to 5 languages in parallel...

✅ Spanish: Completed in 1.2 seconds
✅ French: Completed in 1.4 seconds
✅ German: Completed in 1.3 seconds
✅ Japanese: Completed in 1.5 seconds
✅ Chinese: Completed in 1.1 seconds

📊 Results:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Total execution time: 1.5 seconds
Time saved vs sequential: 5.0 seconds (77% faster)
Translations completed: 5/5

Spanish: ¡Bienvenido a nuestra plataforma!
French: Bienvenue sur notre plateforme!
German: Willkommen auf unserer Plattform!
Japanese: 私たちのプラットフォームへようこそ!
Chinese: 欢迎来到我们的平台!
```

### Example 3: Product Planning Collaboration (Group Chat)

**Scenario:** Three agents (Design, Engineering, Marketing) collaborate on new feature planning.

```bash
python examples/group_chat_example.py
```

**What it does:**

1. **Design Agent**: Proposes UI/UX considerations
2. **Engineering Agent**: Evaluates technical feasibility
3. **Marketing Agent**: Assesses market fit and messaging
4. **Iterative Discussion**: Agents refine proposal through 6 rounds of conversation
5. **Consensus**: Final decision reached when all agents agree

**Expected Output:**

```
💬 Group Chat Orchestration: Product Planning
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Task: Plan new mobile app feature for user authentication

Round 1: Design Agent
"I propose biometric authentication with facial recognition
and fingerprint scanning for seamless user experience..."

Round 2: Engineering Agent
"Facial recognition is feasible with existing SDKs. I recommend
Face ID on iOS and BiometricPrompt on Android. Estimated
development time: 3 weeks..."

Round 3: Marketing Agent
"Biometric auth is a strong selling point. Competitive analysis
shows 78% of top apps now offer this. I suggest positioning as
'secure yet effortless'..."

[... 3 more rounds of discussion ...]

Round 6: Design Agent
"I agree with the phased rollout approach. Let's proceed with
the refined plan."

✅ Consensus reached after 6 rounds

📊 Results:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Total conversation rounds: 6
Participants: 3 agents
Total execution time: 18.7 seconds

Final Decision:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Implement biometric authentication using:
- Face ID (iOS) and BiometricPrompt (Android)
- Fallback to PIN/password for unsupported devices
- Phased rollout: Beta testing → 25% → 50% → 100%
- Marketing positioning: "Secure yet effortless"
- Estimated timeline: 3 weeks development + 2 weeks testing
```

### Example 4: Customer Support Routing (Handoff)

**Scenario:** Route customer queries to appropriate support agents based on complexity and topic.

```bash
python examples/handoff_example.py
```

**What it does:**

1. **Query Classification**: Analyze query to determine complexity and topic
2. **Agent Routing**: Handoff to appropriate agent (basic, escalation, specialist)
3. **Resolution**: Selected agent handles the query
4. **Follow-up**: Determine if further escalation needed

**Expected Output:**

```
🔀 Handoff Orchestration: Customer Support Routing
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Query: "My payment failed and I need a refund"

🔍 Analyzing query...
Classification: Financial issue (refund request)
Confidence: 0.95
Recommended route: Escalation Agent

🔀 Handing off to: Escalation Agent

Escalation Agent processing...
✅ Issue analyzed in 2.1 seconds

📊 Results:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Handled by: Escalation Agent (tier_2)
Resolution time: 2.1 seconds
Escalation needed: No

Resolution:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
I've reviewed your payment failure. Here's what I'll do:

1. Processed full refund of $49.99 to your original payment method
2. Refund will appear in 3-5 business days
3. Identified payment gateway timeout as root cause
4. Added 10% discount code (SORRY10) for your next purchase

Your ticket #REF-12345 has been created for tracking.
Is there anything else I can help you with today?
```

## Advanced Use Cases

### 1. Hierarchical Multi-Agent System

**Scenario:** Build a complex system with coordinator agents managing teams of specialized agents.

```python
from orchestrators.sequential_orchestrator import SequentialOrchestrator
from orchestrators.concurrent_orchestrator import ConcurrentOrchestrator
from agents.coordinator_agent import CoordinatorAgent

# Level 1: Coordinator Agent
coordinator = CoordinatorAgent(name="master_coordinator")

# Level 2: Team Orchestrators
research_team = ConcurrentOrchestrator(agents=[
    ResearchAgent(name="web_researcher"),
    ResearchAgent(name="document_researcher"),
    ResearchAgent(name="data_analyst")
])

content_team = SequentialOrchestrator(agents=[
    WritingAgent(name="draft_writer"),
    EditorAgent(name="copy_editor"),
    EditorAgent(name="fact_checker")
])

# Coordinator orchestrates teams
result = await coordinator.orchestrate(
    teams=[research_team, content_team],
    task="Create comprehensive research report on AI trends"
)
```

**Benefits:**

- Scales to large numbers of agents (10+)
- Clear hierarchy and responsibility
- Easier debugging (isolate issues to specific teams)

### 2. Adaptive Orchestration with Learning

**Scenario:** Orchestrator learns optimal routing strategies based on historical performance.

```python
from orchestrators.adaptive_orchestrator import AdaptiveOrchestrator

# Orchestrator learns from execution history
orchestrator = AdaptiveOrchestrator(
    agents=[basic_support, escalation, specialist],
    learning_enabled=True,
    history_file="routing_history.json"
)

# Over time, learns best routing for query types
result = await orchestrator.run_with_learning(
    query="Payment issue with subscription renewal",
    feedback_score=0.95  # User satisfaction score
)

# View learned routing patterns
print(orchestrator.get_routing_statistics())
```

**Benefits:**

- Improves routing accuracy over time
- Adapts to changing patterns
- Reduces escalations through better initial routing

### 3. Human-in-the-Loop Orchestration

**Scenario:** Include human review checkpoints in agent workflows for critical decisions.

```python
from orchestrators.hitl_orchestrator import HumanInTheLoopOrchestrator

orchestrator = HumanInTheLoopOrchestrator(
    agents=[research, writing, editor],
    review_checkpoints=["after_research", "after_writing"],
    review_timeout_seconds=300  # 5 minutes for human review
)

# Agent pauses for human review at checkpoints
result = await orchestrator.run(
    input_data={"topic": "Company financial forecast"},
    reviewer_email="manager@company.com"
)

# Human approves or rejects at checkpoints
# Agents proceed only after approval
```

**Benefits:**

- Critical decisions require human oversight
- Compliance requirements met
- Quality assurance for sensitive content

### 4. Multi-Modal Multi-Agent System

**Scenario:** Combine text, vision, and data agents for comprehensive analysis.

```python
from orchestrators.multimodal_orchestrator import MultiModalOrchestrator
from agents.vision_agent import VisionAgent
from agents.text_agent import TextAgent
from agents.data_agent import DataAgent

orchestrator = MultiModalOrchestrator(agents=[
    VisionAgent(name="image_analyzer"),      # Analyzes diagrams
    TextAgent(name="text_extractor"),        # Extracts text from images (OCR)
    DataAgent(name="data_validator")         # Validates extracted data
])

# Process mixed content
result = await orchestrator.run(
    inputs={
        "images": ["diagram1.png", "chart2.png"],
        "text": "Financial report Q4 2025",
        "data": "sales_data.csv"
    }
)

print(result.comprehensive_analysis)
```

**Benefits:**

- Handle diverse input types
- Richer analysis through multi-modal fusion
- Extract insights from images, text, and structured data

### 5. Continuous Orchestration (Agent-as-a-Service)

**Scenario:** Deploy orchestrators as always-on services processing requests from queues.

```python
from orchestrators.continuous_orchestrator import ContinuousOrchestrator
from azure.storage.queue import QueueClient

# Queue-based orchestration service
orchestrator = ContinuousOrchestrator(
    agents=[support, escalation, specialist],
    queue_client=QueueClient.from_connection_string(
        conn_str=os.getenv("AZURE_STORAGE_CONNECTION_STRING"),
        queue_name="customer-support-queue"
    )
)

# Process messages continuously
await orchestrator.start_processing(
    max_concurrent_messages=10,
    visibility_timeout_seconds=300
)

# Orchestrator runs 24/7, processing queued requests
# Automatically scales based on queue depth
```

**Benefits:**

- Always-on service availability
- Automatic scaling based on demand
- Decoupled from frontend (asynchronous processing)

## Testing

### Running Unit Tests

```bash
# Run all tests
pytest

# Run with coverage
pytest --cov=agents --cov=orchestrators --cov-report=html

# Run specific test file
pytest tests/test_orchestrators.py

# Run tests matching pattern
pytest -k "test_sequential"
```

### Test Structure

**tests/conftest.py** - Shared fixtures:

```python
import pytest
from agents.research_agent import ResearchAgent

@pytest.fixture
def mock_research_agent():
    """Mock research agent for testing."""
    agent = ResearchAgent(name="test_researcher")
    agent.run = lambda query: {"findings": ["Point 1", "Point 2"]}
    return agent
```

**tests/test_agents.py** - Agent unit tests:

```python
@pytest.mark.asyncio
async def test_research_agent():
    """Test research agent gathers findings."""
    agent = ResearchAgent(name="researcher")
    result = await agent.run(query="AI trends")

    assert len(result.findings) > 0
    assert all(isinstance(f, str) for f in result.findings)
```

**tests/test_orchestrators.py** - Orchestrator tests:

```python
@pytest.mark.asyncio
async def test_sequential_orchestrator(mock_research_agent, mock_writing_agent):
    """Test sequential orchestration executes in order."""
    orchestrator = SequentialOrchestrator(
        agents=[mock_research_agent, mock_writing_agent]
    )

    result = await orchestrator.run(input_data={"topic": "test"})

    assert result.execution_order == ["researcher", "writer"]
    assert result.final_output is not None
```

**tests/test_examples.py** - End-to-end example tests:

```python
@pytest.mark.asyncio
async def test_sequential_example_e2e():
    """Test complete sequential example execution."""
    # Run actual example
    result = await run_sequential_example()

    assert result.research_completed
    assert result.writing_completed
    assert result.editing_completed
    assert len(result.final_article) > 100
```

### Test Coverage Goals

- **Agent Tests**: 90%+ coverage of agent logic
- **Orchestrator Tests**: 95%+ coverage of orchestration patterns
- **Integration Tests**: Cover all 4 example scenarios end-to-end
- **Error Handling**: Test failure scenarios (agent timeout, API errors)

## Troubleshooting

### Common Issue 1: Agents Not Executing in Expected Order

**Symptoms:**

- Sequential orchestration produces unexpected results
- Agents seem to skip or execute out of order

**Possible Causes:**

1. Async/await syntax errors
2. Agent dependencies not properly configured
3. State not passed correctly between agents

**Solutions:**

✅ **Ensure proper async/await usage:**

```python
# ❌ Wrong - missing await
result = orchestrator.run(input_data)

# ✅ Correct - with await
result = await orchestrator.run(input_data)
```

✅ **Verify agent configuration:**

```python
# Check agent dependencies are defined
orchestrator = SequentialOrchestrator(
    agents=[agent1, agent2, agent3],
    enforce_order=True  # Ensure strict ordering
)
```

✅ **Enable detailed logging:**

```python
import logging
logging.basicConfig(level=logging.DEBUG)

# Run orchestrator - logs will show execution order
result = await orchestrator.run(input_data)
```

### Common Issue 2: Concurrent Agents Timing Out

**Symptoms:**

- Concurrent orchestration fails with timeout errors
- Only some agents complete successfully

**Possible Causes:**

1. Timeout too short for agent complexity
2. API rate limiting (too many concurrent requests)
3. Resource contention

**Solutions:**

✅ **Increase timeout:**

```python
orchestrator = ConcurrentOrchestrator(
    agents=translators,
    timeout_seconds=60  # Increase from default 30
)
```

✅ **Limit concurrent agents:**

```python
orchestrator = ConcurrentOrchestrator(
    agents=translators,
    max_concurrent=3  # Limit to 3 simultaneous agents
)
```

✅ **Add retry logic:**

```python
orchestrator = ConcurrentOrchestrator(
    agents=translators,
    retry_failed_agents=True,
    max_retry_attempts=2
)
```

### Common Issue 3: Group Chat Never Terminates

**Symptoms:**

- Group chat runs to max_rounds without reaching consensus
- Conversation loops indefinitely

**Possible Causes:**

1. Termination condition not well-defined
2. Agents generating conflicting responses
3. No consensus mechanism implemented

**Solutions:**

✅ **Define clear termination condition:**

```python
def check_consensus(conversation_history):
    """Return True when all agents agree."""
    last_round = conversation_history[-3:]  # Last 3 messages
    keywords = ["I agree", "sounds good", "let's proceed"]

    return all(
        any(keyword in msg.content for keyword in keywords)
        for msg in last_round
    )

orchestrator = GroupChatOrchestrator(
    agents=[design, engineering, marketing],
    max_rounds=10,
    termination_condition=check_consensus
)
```

✅ **Add moderator agent:**

```python
moderator = ModeratorAgent(
    name="moderator",
    role="Synthesize proposals and call for votes"
)

orchestrator = GroupChatOrchestrator(
    agents=[design, engineering, marketing, moderator],
    moderator=moderator  # Moderator controls conversation flow
)
```

### Common Issue 4: Handoff Routing to Wrong Agent

**Symptoms:**

- Queries routed to incorrect specialist agent
- Customer support tickets misclassified

**Possible Causes:**

1. Routing logic insufficient (simple keyword matching)
2. Query classification model inaccurate
3. Insufficient training data for classification

**Solutions:**

✅ **Improve routing logic with semantic classification:**

```python
from azure.ai.projects import AIProjectClient

def classify_query(query: str) -> str:
    """Use AI to classify query type."""
    client = AIProjectClient.from_connection_string(...)

    classification_prompt = f"""
    Classify this customer query into one category:
    - basic_query (password reset, account info, FAQs)
    - needs_escalation (refunds, complaints, billing issues)
    - technical_specialist (API errors, integration issues, bugs)

    Query: {query}

    Return only the category name.
    """

    response = client.complete(messages=[{"role": "user", "content": classification_prompt}])
    return response.choices[0].message.content.strip()
```

✅ **Add confidence threshold:**

```python
classification_result = classify_query_with_confidence(query)

if classification_result.confidence < 0.8:
    # Low confidence - route to escalation for human review
    return "needs_escalation"
else:
    return classification_result.category
```

✅ **Log routing decisions for analysis:**

```python
import json

routing_log = {
    "query": query,
    "classification": category,
    "confidence": confidence,
    "routed_to": agent_name,
    "timestamp": datetime.now().isoformat()
}

with open("routing_log.jsonl", "a") as f:
    f.write(json.dumps(routing_log) + "\n")

# Analyze logs to improve routing logic
```

## Next Steps

### Learn More About Multi-Agent Systems

1. **[Microsoft Agent Framework Documentation](../../docs/MICROSOFT_AGENT_FRAMEWORK.md)** - Deep dive into Agent Framework capabilities
2. **[Function Calling Guide](../../docs/FUNCTION_CALLING.md)** - Add tools and functions to your agents
3. **[Multi-Modal Guide](../../docs/MULTI_MODAL.md)** - Combine vision and text agents
4. **[Agent Evaluation](../agent-evaluation-framework/README.md)** - Measure multi-agent system quality

### Enhance Your Multi-Agent System

**Add More Orchestration Patterns:**

- State machine orchestration (finite state machines for complex workflows)
- Event-driven orchestration (trigger agents based on events)
- Priority-based orchestration (route to agents based on priority queues)

**Integrate Advanced Features:**

- **Memory Systems**: Give agents long-term memory for context across conversations
- **Tool Integration**: Add MCP servers for GitHub, Azure DevOps, databases
- **Custom Metrics**: Track agent performance (latency, accuracy, cost per pattern)
- **Monitoring Dashboards**: Visualize agent interactions and performance

**Production Deployment:**

- Deploy orchestrators as Azure Functions or Container Apps
- Add authentication and authorization for agent APIs
- Implement rate limiting and quota management
- Set up Application Insights monitoring

### Sample Projects to Build

1. **Content Pipeline**: Research → Writing → Editing → Translation → Publishing
2. **Customer Support System**: Classification → Routing → Resolution → Follow-up
3. **Code Review Workflow**: Security scan → Performance analysis → Best practices check → Human review
4. **Data Processing Pipeline**: Extract → Transform → Validate → Load (ETL with agents)
5. **Multi-Language Chatbot**: Language detection → Translation → Response generation → Translation back

### Community and Support

- **Issues**: Report bugs at [GitHub Issues](https://github.com/your-org/ai-landing-zone/issues)
- **Discussions**: Ask questions at [GitHub Discussions](https://github.com/your-org/ai-landing-zone/discussions)
- **Documentation**: Browse guides at [Developer Starter Kit Docs](../../docs/)
- **Samples**: Explore more samples in [samples/](../)

---

**Congratulations!** 🎉 You've completed the Multi-Agent Orchestration sample. You now understand how to coordinate multiple specialized agents to build sophisticated AI applications. Experiment with different patterns, combine them creatively, and build amazing multi-agent systems!
