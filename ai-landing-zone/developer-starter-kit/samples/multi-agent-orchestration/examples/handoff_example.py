"""
Handoff Orchestration Example: Customer Support Routing

Demonstrates conditional routing where queries are classified
and routed to appropriate support agents based on complexity.
"""

import asyncio
from agents.customer_support_agent import CustomerSupportAgent
from agents.escalation_agent import EscalationAgent
from orchestrators.handoff_orchestrator import HandoffOrchestrator


async def run_handoff_example():
    """Execute handoff orchestration example."""
    
    # Create support agents with different capabilities
    basic_support = CustomerSupportAgent(
        name="basic_support",
        escalation_keywords=["refund", "legal", "manager", "complaint"]
    )
    
    escalation_support = EscalationAgent(
        name="escalation_specialist",
        authorization_level="tier_2",
        max_refund_amount=100.00
    )
    
    # Define routing rules
    agent_routing = {
        "basic_query": basic_support,
        "needs_escalation": escalation_support
    }
    
    # Create handoff orchestrator
    orchestrator = HandoffOrchestrator(
        agents=agent_routing,
        routing_logic=None,  # Uses default keyword-based routing
        confidence_threshold=0.8
    )
    
    # Test query requiring escalation
    result = await orchestrator.run(
        input_data={
            "query": "My payment failed and I need a refund immediately",
            "customer_context": {
                "account_id": "12345",
                "account_age_days": 365,
                "previous_issues": 1
            }
        }
    )
    
    # Display routing decision and response
    print(f"\n✅ Query Routed Successfully:")
    print("=" * 60)
    print(f"Agent: {result.agent_name}")
    print(f"Classification: {result.classification}")
    print(f"Confidence: {result.confidence:.2%}")
    
    print(f"\n💬 Agent Response:")
    print("=" * 60)
    
    if hasattr(result.response, 'customer_message'):
        print(result.response.customer_message)
        print(f"\n📋 Action Taken: {result.response.action_taken}")
        if result.response.ticket_id:
            print(f"🎫 Ticket ID: {result.response.ticket_id}")
    elif hasattr(result.response, 'answer'):
        print(result.response.answer)
    else:
        print(result.response)
    
    print(f"\n⏱️  Resolution time: {result.execution_time:.2f} seconds")
    
    return result


if __name__ == "__main__":
    print("🚀 Handoff Orchestration Example")
    print("=" * 60)
    
    result = asyncio.run(run_handoff_example())
    
    print("\n✅ Example completed successfully!")
