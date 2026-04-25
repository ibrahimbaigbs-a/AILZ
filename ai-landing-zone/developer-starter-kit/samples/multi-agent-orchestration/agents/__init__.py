"""
Specialized Agent Implementations

This module contains specialized agents that can be orchestrated
in various patterns (sequential, concurrent, group chat, handoff).

Each agent focuses on a specific capability:
- ResearchAgent: Gathers information from sources
- WritingAgent: Creates content from research
- EditorAgent: Reviews and polishes content
- TranslatorAgent: Translates to multiple languages
- CustomerSupportAgent: Handles customer inquiries
- EscalationAgent: Manages complex support issues
"""

from agents.research_agent import ResearchAgent
from agents.writing_agent import WritingAgent
from agents.editor_agent import EditorAgent
from agents.translator_agent import TranslatorAgent
from agents.customer_support_agent import CustomerSupportAgent
from agents.escalation_agent import EscalationAgent

__all__ = [
    "ResearchAgent",
    "WritingAgent",
    "EditorAgent",
    "TranslatorAgent",
    "CustomerSupportAgent",
    "EscalationAgent"
]
