"""
Customer Support Agent

Handles basic customer inquiries with predefined knowledge
and escalation logic.

Capabilities:
- FAQ answering
- Order status lookup
- Basic troubleshooting
- Escalation detection
"""

import os
from typing import Dict, Any, Optional, List
from dataclasses import dataclass
from datetime import datetime


@dataclass
class SupportResult:
    """Structured support response."""
    
    answer: str
    needs_escalation: bool
    escalation_reason: Optional[str]
    confidence: float
    knowledge_base_matches: List[str]
    execution_time: float
    timestamp: str


class CustomerSupportAgent:
    """
    Agent specialized in handling customer inquiries.
    
    This agent can:
    - Answer frequently asked questions
    - Provide basic troubleshooting steps
    - Detect when escalation is needed
    - Lookup order/account information
    
    Example:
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
            print(f"Escalating: {response.escalation_reason}")
        else:
            print(response.answer)
    """
    
    def __init__(
        self,
        name: str,
        knowledge_base: Optional[str] = None,
        escalation_keywords: Optional[List[str]] = None,
        temperature: float = 0.7,
        timeout_seconds: int = 30
    ):
        """
        Initialize Customer Support Agent.
        
        Args:
            name: Agent identifier
            knowledge_base: Path to FAQ/knowledge base file
            escalation_keywords: Keywords triggering escalation
            temperature: Model temperature
            timeout_seconds: Timeout for agent execution
        """
        self.name = name
        self.knowledge_base = knowledge_base
        self.escalation_keywords = escalation_keywords or [
            "refund", "legal", "manager", "complaint", "lawsuit"
        ]
        self.temperature = temperature
        self.timeout_seconds = timeout_seconds
        
        # Azure AI Foundry connection
        self.endpoint = os.getenv("AZURE_AI_FOUNDRY_ENDPOINT")
        self.deployment = os.getenv("AZURE_AI_FOUNDRY_DEPLOYMENT", "gpt-5-1")
    
    async def run(
        self,
        query: str,
        customer_context: Optional[Dict[str, Any]] = None
    ) -> SupportResult:
        """
        Execute customer support task.
        
        Args:
            query: Customer query or question
            customer_context: Customer account info, history, etc.
        
        Returns:
            SupportResult with answer or escalation decision
        """
        start_time = datetime.now()
        
        # Check if escalation needed based on keywords
        needs_escalation = self._check_escalation_needed(query)
        
        if needs_escalation:
            escalation_reason = self._determine_escalation_reason(query)
            answer = f"This query requires specialist attention. Reason: {escalation_reason}"
        else:
            support_prompt = self._build_support_prompt(query, customer_context)
            
            # TODO: Call Azure AI Foundry API
            # answer = await self._call_foundry_api(support_prompt)
            
            # Simulated answer (replace with actual API call)
            answer = self._simulate_support_response(query)
            escalation_reason = None
        
        execution_time = (datetime.now() - start_time).total_seconds()
        
        return SupportResult(
            answer=answer,
            needs_escalation=needs_escalation,
            escalation_reason=escalation_reason,
            confidence=0.90 if not needs_escalation else 0.95,
            knowledge_base_matches=["FAQ #123", "KB Article #456"],
            execution_time=execution_time,
            timestamp=datetime.now().isoformat()
        )
    
    def _check_escalation_needed(self, query: str) -> bool:
        """Check if query contains escalation keywords."""
        query_lower = query.lower()
        return any(keyword in query_lower for keyword in self.escalation_keywords)
    
    def _determine_escalation_reason(self, query: str) -> str:
        """Determine reason for escalation."""
        query_lower = query.lower()
        
        if "refund" in query_lower:
            return "Financial/refund request"
        elif "legal" in query_lower or "lawsuit" in query_lower:
            return "Legal matter"
        elif "manager" in query_lower or "complaint" in query_lower:
            return "Customer complaint requiring management review"
        else:
            return "Complex issue requiring specialist"
    
    def _build_support_prompt(
        self,
        query: str,
        customer_context: Optional[Dict[str, Any]]
    ) -> str:
        """Build customer support prompt for AI model."""
        
        prompt = f"""You are a customer support specialist.

Customer Query: {query}

Instructions:
1. Provide a helpful, friendly response
2. Use knowledge base if relevant information exists
3. Offer clear step-by-step guidance when applicable
4. Be empathetic and professional

Generate a support response now.
"""
        
        if customer_context:
            prompt += f"\n\nCustomer Context:\n{customer_context}"
        
        return prompt
    
    def _simulate_support_response(self, query: str) -> str:
        """
        Simulate support response (placeholder for actual API call).
        
        In production, replace this with actual Azure AI Foundry API call.
        """
        if "password" in query.lower():
            return """I'd be happy to help you reset your password!

Here are the steps:
1. Go to the login page
2. Click "Forgot Password?"
3. Enter your email address
4. Check your email for the reset link (arrives in 2-3 minutes)
5. Follow the link to create a new password

If you don't receive the email within 5 minutes, please check your spam folder.

Is there anything else I can help you with today?"""
        
        return f"Thank you for your query: {query}. Let me help you with that!"
    
    async def _call_foundry_api(self, prompt: str) -> str:
        """Call Azure AI Foundry API (production implementation)."""
        raise NotImplementedError("Implement Azure AI Foundry API call in production")
