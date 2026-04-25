"""
Handoff Orchestrator

Routes requests to appropriate agents based on runtime conditions.

Pattern: Input → Classify → Route to Agent A/B/C → Output
"""

import asyncio
from typing import Dict, Any, Callable, Optional
from dataclasses import dataclass
from datetime import datetime


@dataclass
class HandoffResult:
    """Result from handoff orchestration."""
    
    agent_name: str
    response: Any
    classification: str
    confidence: float
    execution_time: float
    timestamp: str


class HandoffOrchestrator:
    """
    Orchestrates conditional routing to appropriate agents.
    
    Analyzes input and routes to the best-suited agent
    based on classification logic.
    
    Example:
        handoff_rules = {
            "basic_query": CustomerSupportAgent(name="basic"),
            "needs_escalation": EscalationAgent(name="escalation"),
            "technical": SpecialistAgent(name="tech")
        }
        
        orchestrator = HandoffOrchestrator(
            agents=handoff_rules,
            routing_logic=classify_query
        )
        
        result = await orchestrator.run(
            input_data={"query": "My payment failed"}
        )
    """
    
    def __init__(
        self,
        agents: Dict[str, Any],
        routing_logic: Optional[Callable] = None,
        confidence_threshold: float = 0.8
    ):
        """
        Initialize Handoff Orchestrator.
        
        Args:
            agents: Dictionary mapping categories to agents
            routing_logic: Function to classify input and route
            confidence_threshold: Minimum confidence for routing
        """
        self.agents = agents
        self.routing_logic = routing_logic or self._default_routing
        self.confidence_threshold = confidence_threshold
    
    def _default_routing(self, input_data: Dict[str, Any]) -> tuple[str, float]:
        """Default routing logic based on keywords."""
        query = input_data.get("query", "").lower()
        
        escalation_keywords = ["refund", "legal", "manager", "complaint"]
        if any(keyword in query for keyword in escalation_keywords):
            return "needs_escalation", 0.95
        
        technical_keywords = ["api", "integration", "error", "bug"]
        if any(keyword in query for keyword in technical_keywords):
            return "technical_specialist", 0.90
        
        return "basic_query", 0.85
    
    async def run(self, input_data: Dict[str, Any]) -> HandoffResult:
        """
        Execute handoff routing.
        
        Args:
            input_data: Request to route
        
        Returns:
            HandoffResult with agent response and routing details
        """
        start_time = datetime.now()
        
        print(f"\n🔀 Handoff Orchestration: Customer Support Routing")
        print("=" * 60)
        print(f"\nQuery: {input_data.get('query', input_data)}")
        
        # Classify query
        classification, confidence = self.routing_logic(input_data)
        
        print(f"\n🔍 Analyzing query...")
        print(f"Classification: {classification}")
        print(f"Confidence: {confidence:.2f}")
        
        # Select agent
        if classification in self.agents:
            selected_agent = self.agents[classification]
            print(f"Recommended route: {selected_agent.name}")
        else:
            # Default to first agent if classification not found
            selected_agent = list(self.agents.values())[0]
            print(f"⚠️  Classification not found, defaulting to: {selected_agent.name}")
        
        # Execute selected agent
        print(f"\n🔀 Handing off to: {selected_agent.name}\n")
        
        if hasattr(selected_agent, 'run'):
            response = await selected_agent.run(
                query=input_data.get("query", input_data),
                customer_context=input_data.get("customer_context")
            )
        else:
            response = f"Agent {selected_agent.name} processed the request"
        
        execution_time = (datetime.now() - start_time).total_seconds()
        
        print(f"\n📊 Results:")
        print("=" * 60)
        print(f"Handled by: {selected_agent.name}")
        print(f"Resolution time: {execution_time:.2f} seconds")
        
        return HandoffResult(
            agent_name=selected_agent.name,
            response=response,
            classification=classification,
            confidence=confidence,
            execution_time=execution_time,
            timestamp=datetime.now().isoformat()
        )
