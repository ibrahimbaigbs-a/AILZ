# Microsoft Agent Framework - Workflow Patterns Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 40-50 minutes  
**Difficulty Level:** ⭐⭐⭐ Advanced

## Overview

**What are Workflow-as-Agent Patterns?**  
Instead of writing traditional workflows with rigid step-by-step code, workflow-as-agent patterns let AI agents dynamically orchestrate complex processes. Think of it like having an intelligent project manager who can adapt the workflow based on what's happening, rather than following a fixed checklist.

**In Simple Terms:**  
Traditional workflow: "Always do step A, then B, then C" (breaks if something unexpected happens)  
Workflow-as-agent: "Achieve goal X, figure out the best path" (adapts to circumstances)

**Real-World Example:**

**Traditional Workflow (Rigid):**

```
1. Extract data from PDF
2. Validate data format
3. Store in database
4. Send confirmation email
```

If step 1 fails (PDF is an image), the whole workflow fails.

**Workflow-as-Agent (Adaptive):**

```
Goal: Process document and store data
Agent decides:
- Is this a PDF or image? Use appropriate extraction method
- Is data complete? If not, request missing fields
- Does database already have this record? Update instead of insert
- Did user request notification? Send email, otherwise skip
```

**📚 Glossary of Terms:**

- **Workflow** - A sequence of steps to accomplish a goal
- **State Machine** - System that transitions through defined states
- **Orchestration** - Coordinating multiple steps or agents
- **Conditional Logic** - Different paths based on conditions
- **Error Recovery** - Handling failures and retrying
- **Compensation** - Undoing steps when workflow fails
- **Saga Pattern** - Managing distributed transactions across services

---

## Table of Contents

1. [When to Use Workflow-as-Agent](#when-to-use-workflow-as-agent)
2. [Basic Workflow Pattern](#basic-workflow-pattern)
3. [Advanced Patterns](#advanced-patterns)
4. [Error Handling and Recovery](#error-handling-and-recovery)
5. [State Management](#state-management)
6. [Best Practices](#best-practices)
7. [Production Considerations](#production-considerations)
8. [Next Steps](#next-steps)

---

## When to Use Workflow-as-Agent

**✅ Good Use Cases:**

- **Document Processing Pipeline** - Extract → Validate → Transform → Store
- **Approval Workflows** - Submit → Review → Approve/Reject → Notify
- **Data Migration** - Extract → Transform → Validate → Load
- **Incident Response** - Detect → Investigate → Remediate → Report
- **Customer Onboarding** - Collect info → Verify → Provision → Welcome

**❌ When NOT to Use:**

- Simple single-step tasks (use regular function calling)
- Real-time requirements <100ms (too slow)
- Workflows where AI decision-making isn't needed
- Workflows requiring guaranteed deterministic behavior

---

## Basic Workflow Pattern

### Pattern 1: Linear Workflow with Agent Orchestration

```python
"""Linear workflow coordinated by an agent."""
from agent_framework import Agent, AgentConfig, FunctionTool
from azure.identity import DefaultAzureCredential
from typing import Dict, Any, List
import os

class DocumentProcessingWorkflow:
    """Agent-orchestrated document processing workflow."""

    def __init__(self):
        self.credential = DefaultAzureCredential()

        # Create orchestrator agent
        self.orchestrator = self._create_orchestrator()

        # Workflow tools
        self.tools = [
            FunctionTool.from_function(self.extract_document),
            FunctionTool.from_function(self.validate_data),
            FunctionTool.from_function(self.transform_data),
            FunctionTool.from_function(self.store_data),
            FunctionTool.from_function(self.send_notification)
        ]

    def _create_orchestrator(self) -> Agent:
        """Create workflow orchestrator agent."""
        config = AgentConfig(
            name="workflow-orchestrator",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            deployment="gpt-5.1",
            credential=self.credential,
            instructions=\"\"\"You are a document processing workflow orchestrator.

            Your job:
            1. Extract data from the document using extract_document()
            2. Validate the extracted data using validate_data()
            3. Transform data to required format using transform_data()
            4. Store data in database using store_data()
            5. Send success notification using send_notification()

            Handle errors gracefully:
            - If extraction fails, try alternative methods
            - If validation fails, report which fields are invalid
            - If storage fails, retry once, then report failure

            Always explain what you're doing at each step.
            \"\"\"
        )
        return Agent(config=config, tools=self.tools)

    # Workflow step functions
    def extract_document(self, file_path: str) -> Dict[str, Any]:
        """
        Extract data from document.

        Args:
            file_path: Path to document file

        Returns:
            Extracted data or error
        """
        try:
            # Simplified - in production, use proper document processing
            return {
                "success": True,
                "data": {
                    "invoice_number": "INV-2025-001",
                    "date": "2025-11-26",
                    "total": 1250.00,
                    "vendor": "Acme Corp"
                }
            }
        except Exception as e:
            return {"success": False, "error": str(e)}

    def validate_data(self, data: Dict) -> Dict[str, Any]:
        """
        Validate extracted data.

        Args:
            data: Data to validate

        Returns:
            Validation result
        """
        required_fields = ["invoice_number", "date", "total", "vendor"]
        missing = [f for f in required_fields if f not in data]

        if missing:
            return {
                "valid": False,
                "missing_fields": missing,
                "message": f"Missing required fields: {', '.join(missing)}"
            }

        return {"valid": True, "message": "All fields present"}

    def transform_data(self, data: Dict) -> Dict[str, Any]:
        """
        Transform data to required format.

        Args:
            data: Data to transform

        Returns:
            Transformed data
        """
        return {
            "success": True,
            "transformed": {
                "id": data.get("invoice_number"),
                "transaction_date": data.get("date"),
                "amount": float(data.get("total", 0)),
                "supplier": data.get("vendor"),
                "status": "pending"
            }
        }

    def store_data(self, data: Dict) -> Dict[str, Any]:
        """
        Store data in database.

        Args:
            data: Data to store

        Returns:
            Storage result
        """
        try:
            # Simplified - in production, use actual database
            print(f"Storing data: {data}")
            return {
                "success": True,
                "record_id": "REC-2025-12345",
                "message": "Data stored successfully"
            }
        except Exception as e:
            return {"success": False, "error": str(e)}

    def send_notification(self, recipient: str, message: str) -> Dict[str, Any]:
        """
        Send notification email.

        Args:
            recipient: Email recipient
            message: Notification message

        Returns:
            Send result
        """
        print(f"Sending notification to {recipient}: {message}")
        return {"success": True, "message": "Notification sent"}

    def run(self, document_path: str) -> str:
        """
        Execute the workflow.

        Args:
            document_path: Path to document to process

        Returns:
            Workflow result
        """
        prompt = f\"\"\"Process this document through the complete workflow:
        File: {document_path}

        Steps:
        1. Extract data from the document
        2. Validate all required fields are present
        3. Transform to database format
        4. Store in database
        5. Send success notification to admin@example.com

        Report the status after each step.
        \"\"\"

        result = self.orchestrator.run(prompt)
        return result

# Usage
workflow = DocumentProcessingWorkflow()
result = workflow.run("invoices/invoice_001.pdf")
print(result)
```

**Agent Output Example:**

```
📄 Step 1: Extracting data from invoice_001.pdf
✅ Extracted: Invoice INV-2025-001, Total: $1,250.00

📋 Step 2: Validating extracted data
✅ Validation passed: All required fields present

🔄 Step 3: Transforming data to database format
✅ Transformed successfully

💾 Step 4: Storing data in database
✅ Stored as record REC-2025-12345

📧 Step 5: Sending notification
✅ Notification sent to admin@example.com

✅ Workflow completed successfully!
```

---

## Advanced Patterns

### Pattern 2: Conditional Workflow (Branching Logic)

Agent makes decisions about which path to take:

```python
"""Conditional workflow with branching logic."""

class ConditionalWorkflow:
    \"\"\"Workflow with conditional paths.\"\"\"

    def __init__(self):
        self.credential = DefaultAzureCredential()
        config = AgentConfig(
            name="conditional-workflow",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            deployment="gpt-5.1",
            credential=self.credential,
            instructions=\"\"\"You orchestrate approval workflows.

            Workflow rules:
            - Amount < $1,000: Auto-approve
            - Amount $1,000-$10,000: Manager approval required
            - Amount > $10,000: Executive approval required

            For approvals:
            1. Check amount and determine approval level
            2. Send to appropriate approver(s)
            3. If approved, process payment
            4. If rejected, notify requester with reason
            5. Send final status notification
            \"\"\"
        )

        self.agent = Agent(config=config, tools=[
            FunctionTool.from_function(self.check_amount),
            FunctionTool.from_function(self.request_manager_approval),
            FunctionTool.from_function(self.request_executive_approval),
            FunctionTool.from_function(self.auto_approve),
            FunctionTool.from_function(self.process_payment),
            FunctionTool.from_function(self.send_rejection_notice)
        ])

    def check_amount(self, amount: float) -> Dict[str, Any]:
        \"\"\"Determine approval level based on amount.\"\"\"
        if amount < 1000:
            return {\"level\": \"auto\", \"message\": \"Auto-approval threshold\"}
        elif amount < 10000:
            return {\"level\": \"manager\", \"message\": \"Manager approval required\"}
        else:
            return {\"level\": \"executive\", \"message\": \"Executive approval required\"}

    def auto_approve(self, request_id: str) -> Dict:
        \"\"\"Auto-approve request.\"\"\"
        return {\"approved\": True, \"approver\": \"system\", \"request_id\": request_id}

    def request_manager_approval(self, request_id: str, manager: str) -> Dict:
        \"\"\"Request manager approval (simplified).\"\"\"
        # In production, this would send actual approval request
        return {\"approved\": True, \"approver\": manager, \"request_id\": request_id}

    def request_executive_approval(self, request_id: str, executive: str) -> Dict:
        \"\"\"Request executive approval (simplified).\"\"\"
        return {\"approved\": True, \"approver\": executive, \"request_id\": request_id}

    def process_payment(self, request_id: str, amount: float) -> Dict:
        \"\"\"Process approved payment.\"\"\"
        return {
            \"success\": True,
            \"payment_id\": f\"PAY-{request_id}\",
            \"amount\": amount,
            \"status\": \"processed\"
        }

    def send_rejection_notice(self, requester: str, reason: str) -> Dict:
        \"\"\"Send rejection notification.\"\"\"
        return {\"sent\": True, \"recipient\": requester, \"reason\": reason}

    def run(self, request_id: str, amount: float, description: str) -> str:
        \"\"\"Execute conditional approval workflow.\"\"\"
        prompt = f\"\"\"Process this approval request:
        Request ID: {request_id}
        Amount: ${amount:,.2f}
        Description: {description}

        Follow the approval workflow rules based on the amount.
        Report each decision and action.
        \"\"\"
        return self.agent.run(prompt)

# Usage
workflow = ConditionalWorkflow()

# Small amount - auto-approved
print(workflow.run(\"REQ-001\", 500, \"Office supplies\"))

# Medium amount - manager approval
print(workflow.run(\"REQ-002\", 5000, \"New laptops\"))

# Large amount - executive approval
print(workflow.run(\"REQ-003\", 50000, \"Cloud infrastructure\"))
```

### Pattern 3: Parallel Execution with Aggregation

Execute multiple tasks concurrently and combine results:

```python
"""Parallel workflow pattern."""
from concurrent.futures import ThreadPoolExecutor, as_completed
from typing import List

class ParallelWorkflow:
    \"\"\"Execute tasks in parallel and aggregate results.\"\"\"

    def __init__(self):
        self.credential = DefaultAzureCredential()
        config = AgentConfig(
            name=\"aggregator\",
            deployment=\"gpt-5.1\",
            endpoint=os.getenv(\"AZURE_AI_FOUNDRY_ENDPOINT\"),
            credential=self.credential,
            instructions=\"\"\"You aggregate results from parallel tasks.

            Your job:
            1. Review results from all parallel tasks
            2. Identify any failures or issues
            3. Combine successful results into coherent summary
            4. Recommend next actions based on aggregate data
            \"\"\"
        )
        self.aggregator = Agent(config=config)

    def check_security_compliance(self, resource_id: str) -> Dict:
        \"\"\"Check security compliance (simulated).\"\"\"
        import time
        time.sleep(1)  # Simulate API call
        return {
            \"resource_id\": resource_id,
            \"task\": \"security_compliance\",
            \"status\": \"compliant\",
            \"issues\": []
        }

    def check_cost_optimization(self, resource_id: str) -> Dict:
        \"\"\"Check cost optimization opportunities (simulated).\"\"\"
        import time
        time.sleep(1)
        return {
            \"resource_id\": resource_id,
            \"task\": \"cost_optimization\",
            \"status\": \"completed\",
            \"savings_potential\": \"$150/month\"
        }

    def check_performance_metrics(self, resource_id: str) -> Dict:
        \"\"\"Check performance metrics (simulated).\"\"\"
        import time
        time.sleep(1)
        return {
            \"resource_id\": resource_id,
            \"task\": \"performance\",
            \"status\": \"healthy\",
            \"cpu_usage\": \"45%\",
            \"memory_usage\": \"60%\"
        }

    def run_parallel_checks(self, resource_id: str) -> List[Dict]:
        \"\"\"Run all checks in parallel.\"\"\"
        tasks = [
            self.check_security_compliance,
            self.check_cost_optimization,
            self.check_performance_metrics
        ]

        results = []
        with ThreadPoolExecutor(max_workers=3) as executor:
            futures = {executor.submit(task, resource_id): task.__name__
                      for task in tasks}

            for future in as_completed(futures):
                try:
                    result = future.result()
                    results.append(result)
                    print(f\"✅ Completed: {futures[future]}\")
                except Exception as e:
                    results.append({
                        \"task\": futures[future],
                        \"status\": \"failed\",
                        \"error\": str(e)
                    })

        return results

    def run(self, resource_id: str) -> str:
        \"\"\"Execute parallel workflow and aggregate.\"\"\"
        print(f\"🔄 Running parallel checks for {resource_id}...\\n\")

        # Execute tasks in parallel
        results = self.run_parallel_checks(resource_id)

        # Agent aggregates and interprets results
        prompt = f\"\"\"I ran parallel checks on Azure resource {resource_id}.

        Results:
        {results}

        Please:
        1. Summarize the overall health status
        2. Highlight any issues or concerns
        3. List actionable recommendations
        4. Estimate impact of suggested improvements
        \"\"\"

        summary = self.aggregator.run(prompt)
        return summary

# Usage
workflow = ParallelWorkflow()
result = workflow.run(\"vm-prod-001\")
print(result)
```

### Pattern 4: Saga Pattern with Compensation

Handle distributed transactions with rollback capabilities:

```python
"""Saga pattern for distributed transactions."""

class SagaWorkflow:
    \"\"\"Workflow with compensation (rollback) capabilities.\"\"\"

    def __init__(self):
        self.executed_steps = []
        self.credential = DefaultAzureCredential()

        config = AgentConfig(
            name=\"saga-orchestrator\",
            deployment=\"gpt-5.1\",
            endpoint=os.getenv(\"AZURE_AI_FOUNDRY_ENDPOINT\"),
            credential=self.credential,
            instructions=\"\"\"You orchestrate a distributed transaction workflow.

            Execute steps in order:
            1. reserve_inventory
            2. charge_payment
            3. create_shipment
            4. send_confirmation

            If ANY step fails:
            - Stop execution
            - Compensate (undo) all previous steps in reverse order
            - Report failure with details

            Track which steps completed successfully for compensation.
            \"\"\"
        )

        self.agent = Agent(config=config, tools=[
            FunctionTool.from_function(self.reserve_inventory),
            FunctionTool.from_function(self.charge_payment),
            FunctionTool.from_function(self.create_shipment),
            FunctionTool.from_function(self.send_confirmation),
            FunctionTool.from_function(self.compensate_reservation),
            FunctionTool.from_function(self.compensate_payment),
            FunctionTool.from_function(self.compensate_shipment)
        ])

    def reserve_inventory(self, product_id: str, quantity: int) -> Dict:
        \"\"\"Reserve inventory.\"\"\"
        self.executed_steps.append(\"reserve_inventory\")
        # Simulate potential failure
        return {\"success\": True, \"reservation_id\": \"RES-001\"}

    def charge_payment(self, amount: float, card_token: str) -> Dict:
        \"\"\"Charge payment.\"\"\"
        self.executed_steps.append(\"charge_payment\")
        # Simulate failure for demonstration
        return {\"success\": False, \"error\": \"Card declined\"}

    def create_shipment(self, order_id: str, address: str) -> Dict:
        \"\"\"Create shipment.\"\"\"
        self.executed_steps.append(\"create_shipment\")
        return {\"success\": True, \"tracking_number\": \"TRACK-001\"}

    def send_confirmation(self, email: str, order_id: str) -> Dict:
        \"\"\"Send order confirmation.\"\"\"
        self.executed_steps.append(\"send_confirmation\")
        return {\"success\": True, \"sent_to\": email}

    # Compensation functions
    def compensate_reservation(self, reservation_id: str) -> Dict:
        \"\"\"Undo inventory reservation.\"\"\"
        return {\"compensated\": True, \"action\": \"Inventory released\"}

    def compensate_payment(self, transaction_id: str) -> Dict:
        \"\"\"Refund payment.\"\"\"
        return {\"compensated\": True, \"action\": \"Payment refunded\"}

    def compensate_shipment(self, tracking_number: str) -> Dict:
        \"\"\"Cancel shipment.\"\"\"
        return {\"compensated\": True, \"action\": \"Shipment cancelled\"}

    def run(self, order_data: Dict) -> str:
        \"\"\"Execute saga workflow.\"\"\"
        self.executed_steps = []

        prompt = f\"\"\"Process this order through the saga workflow:
        Order: {order_data}

        Execute steps in order. If any step fails, compensate all previous steps.

        Report:
        - Each step execution result
        - If failure occurs, which compensation steps were run
        - Final outcome (success or failure with reason)
        \"\"\"

        return self.agent.run(prompt)

# Usage
workflow = SagaWorkflow()
result = workflow.run({
    \"product_id\": \"PROD-123\",
    \"quantity\": 2,
    \"amount\": 99.99,
    \"card_token\": \"tok_visa_4242\",
    \"email\": \"customer@example.com\",
    \"address\": \"123 Main St, Seattle, WA\"
})
print(result)
```

---

## Error Handling and Recovery

### Retry with Exponential Backoff

```python
"""Retry failed steps with backoff.\"\"\"
from tenacity import retry, stop_after_attempt, wait_exponential
import functools

def retriable_step(func):
    \"\"\"Decorator for retriable workflow steps.\"\"\"
    @retry(
        stop=stop_after_attempt(3),
        wait=wait_exponential(multiplier=1, min=2, max=10)
    )
    @functools.wraps(func)
    def wrapper(*args, **kwargs):
        print(f\"🔄 Attempting: {func.__name__}\")
        result = func(*args, **kwargs)

        if not result.get(\"success\"):
            raise Exception(result.get(\"error\", \"Unknown error\"))

        print(f\"✅ Success: {func.__name__}\")
        return result

    return wrapper

# Apply to workflow steps
class ResilientWorkflow:
    @retriable_step
    def call_external_api(self, endpoint: str) -> Dict:
        \"\"\"Call external API with retry.\"\"\"
        # Simulated API call
        import random
        if random.random() < 0.5:  # 50% failure rate
            return {\"success\": False, \"error\": \"API timeout\"}
        return {\"success\": True, \"data\": \"result\"}
```

---

## State Management

### Persist Workflow State

```python
"""Persist workflow state for long-running workflows.\"\"\"
import json
from datetime import datetime
from pathlib import Path

class StatefulWorkflow:
    \"\"\"Workflow with persistent state.\"\"\"

    def __init__(self, workflow_id: str):
        self.workflow_id = workflow_id
        self.state_file = Path(f\"workflow_state_{workflow_id}.json\")
        self.state = self.load_state()

    def load_state(self) -> Dict:
        \"\"\"Load workflow state from disk.\"\"\"
        if self.state_file.exists():
            with open(self.state_file) as f:
                return json.load(f)
        return {
            \"workflow_id\": self.workflow_id,
            \"status\": \"initialized\",
            \"completed_steps\": [],
            \"current_step\": None,
            \"created_at\": datetime.now().isoformat(),
            \"updated_at\": datetime.now().isoformat()
        }

    def save_state(self):
        \"\"\"Save workflow state to disk.\"\"\"
        self.state[\"updated_at\"] = datetime.now().isoformat()
        with open(self.state_file, \"w\") as f:
            json.dump(self.state, f, indent=2)

    def mark_step_complete(self, step_name: str, result: Any):
        \"\"\"Mark a step as completed.\"\"\"
        self.state[\"completed_steps\"].append({
            \"step\": step_name,
            \"result\": str(result),
            \"timestamp\": datetime.now().isoformat()
        })
        self.save_state()

    def can_skip_step(self, step_name: str) -> bool:
        \"\"\"Check if step already completed (for restart scenarios).\"\"\"
        return any(s[\"step\"] == step_name for s in self.state[\"completed_steps\"])

    def resume(self) -> str:
        \"\"\"Resume workflow from saved state.\"\"\"
        print(f\"📂 Resuming workflow {self.workflow_id}\")
        print(f\"📊 Completed steps: {len(self.state['completed_steps'])}\")
        return f\"Workflow resumed from step: {self.state.get('current_step', 'start')}\"
```

---

## Best Practices

### 1. Clear Workflow Instructions

**✅ Good:**

```python
instructions=\"\"\"You orchestrate a data migration workflow.

Steps (execute in order):
1. extract_source_data() - Get data from legacy system
2. validate_data_quality() - Check for missing/invalid data
3. transform_schema() - Convert to new format
4. load_to_target() - Import to new system
5. verify_migration() - Confirm data integrity

Error handling:
- If extraction fails: Retry up to 3 times
- If validation fails: Log issues and continue with valid records
- If loading fails: Rollback and report error
- Always log progress for auditing
\"\"\"
```

### 2. Idempotent Operations

Make steps safe to retry:

```python
def store_record(record_id: str, data: Dict) -> Dict:
    \"\"\"Store record (idempotent).\"\"\"
    # Check if already exists
    existing = get_record(record_id)
    if existing:
        return {\"success\": True, \"message\": \"Already exists\", \"created\": False}

    # Create new record
    create_record(record_id, data)
    return {\"success\": True, \"message\": \"Created\", \"created\": True}
```

### 3. Comprehensive Logging

```python
import logging

logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s [%(levelname)s] %(message)s'
)
logger = logging.getLogger(__name__)

def logged_step(step_name: str, func):
    \"\"\"Log step execution.\"\"\"
    logger.info(f\"Starting step: {step_name}\")
    try:
        result = func()
        logger.info(f\"Completed step: {step_name} - {result}\")
        return result
    except Exception as e:
        logger.error(f\"Failed step: {step_name} - {str(e)}\")
        raise
```

---

## Production Considerations

### Monitoring and Alerting

```python
\"\"\"Monitor workflow execution.\"\"\"
from azure.monitor.opentelemetry import setup_observability

# Enable telemetry
setup_observability(
    connection_string=os.getenv(\"APPLICATIONINSIGHTS_CONNECTION_STRING\")
)

# Track workflow metrics
from opentelemetry import trace

tracer = trace.get_tracer(__name__)

def run_workflow_with_tracking(workflow_id: str):
    \"\"\"Run workflow with telemetry.\"\"\"
    with tracer.start_as_current_span(\"workflow_execution\") as span:
        span.set_attribute(\"workflow.id\", workflow_id)
        span.set_attribute(\"workflow.type\", \"document_processing\")

        try:
            result = execute_workflow(workflow_id)
            span.set_attribute(\"workflow.status\", \"success\")
            return result
        except Exception as e:
            span.set_attribute(\"workflow.status\", \"failed\")
            span.record_exception(e)
            raise
```

---

## Next Steps

- **[Agent Evaluation](EVALUATION.md)** - Test workflow reliability and accuracy
- **[Observability](OBSERVABILITY.md)** - Monitor workflow execution in production
- **[Production Deployment](../deployment/production-guide.md)** - Deploy workflows to Azure

---

## Resources

- [Azure Durable Functions](https://learn.microsoft.com/en-us/azure/azure-functions/durable/)
- [Saga Pattern Documentation](https://microservices.io/patterns/data/saga.html)
- [Workflow Patterns Reference](http://www.workflowpatterns.com/)
