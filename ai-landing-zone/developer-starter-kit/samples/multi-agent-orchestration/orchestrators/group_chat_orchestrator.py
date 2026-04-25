"""
Group Chat Orchestrator

Enables multiple agents to communicate in a shared conversation
space for collaborative problem-solving.

Pattern: Agents communicate back-and-forth until consensus
"""

import asyncio
from typing import List, Dict, Any, Callable, Optional
from dataclasses import dataclass
from datetime import datetime


@dataclass
class GroupChatResult:
    """Result from group chat orchestration."""
    
    conversation_history: List[Dict[str, str]]
    final_decision: str
    total_rounds: int
    participants: List[str]
    total_execution_time: float
    timestamp: str


class GroupChatOrchestrator:
    """
    Orchestrates agents in collaborative group discussions.
    
    Agents communicate iteratively until reaching consensus
    or maximum rounds.
    
    Example:
        orchestrator = GroupChatOrchestrator(
            agents=[DesignAgent(), EngineeringAgent(), MarketingAgent()],
            max_rounds=10,
            termination_condition="consensus_reached"
        )
        
        result = await orchestrator.run(
            input_data={"task": "Plan new mobile app feature"}
        )
        
        print(result.final_decision)
    """
    
    def __init__(
        self,
        agents: List[Any],
        max_rounds: int = 10,
        termination_condition: Optional[Callable] = None
    ):
        """
        Initialize Group Chat Orchestrator.
        
        Args:
            agents: List of agents participating in discussion
            max_rounds: Maximum conversation rounds
            termination_condition: Function to check if consensus reached
        """
        self.agents = agents
        self.max_rounds = max_rounds
        self.termination_condition = termination_condition or self._default_termination
    
    def _default_termination(self, conversation_history: List[Dict[str, str]]) -> bool:
        """Default termination: check for agreement keywords."""
        if len(conversation_history) < len(self.agents):
            return False
        
        recent_messages = conversation_history[-(len(self.agents)):]
        agreement_keywords = ["I agree", "sounds good", "let's proceed", "approved"]
        
        return all(
            any(keyword.lower() in msg["content"].lower() for keyword in agreement_keywords)
            for msg in recent_messages
        )
    
    async def run(self, input_data: Dict[str, Any]) -> GroupChatResult:
        """
        Execute group chat discussion.
        
        Args:
            input_data: Discussion topic and context
        
        Returns:
            GroupChatResult with conversation history and decision
        """
        start_time = datetime.now()
        
        print(f"\n💬 Group Chat Orchestration: Product Planning")
        print("=" * 60)
        print(f"\nTask: {input_data.get('task', 'Collaborative discussion')}\n")
        
        conversation_history = []
        current_round = 0
        
        # Initial round: all agents provide input
        for agent in self.agents:
            current_round += 1
            print(f"Round {current_round}: {agent.name}")
            
            # Simulate agent contribution (in production, call agent.run())
            message = f"{agent.name} proposes: [Analysis and recommendations for {input_data.get('task')}]"
            
            conversation_history.append({
                "round": current_round,
                "agent": agent.name,
                "content": message
            })
            
            print(f"{message[:100]}...")
        
        # Continue discussion until consensus or max rounds
        while current_round < self.max_rounds:
            if self.termination_condition(conversation_history):
                print(f"\n✅ Consensus reached after {current_round} rounds")
                break
            
            # Rotate through agents for continued discussion
            for agent in self.agents:
                current_round += 1
                
                if current_round > self.max_rounds:
                    break
                
                # Agent reviews conversation and responds
                message = f"{agent.name} responds based on discussion..."
                conversation_history.append({
                    "round": current_round,
                    "agent": agent.name,
                    "content": message
                })
        
        final_decision = self._synthesize_decision(conversation_history)
        
        total_time = (datetime.now() - start_time).total_seconds()
        
        print(f"\n📊 Results:")
        print("=" * 60)
        print(f"Total conversation rounds: {current_round}")
        print(f"Participants: {len(self.agents)} agents")
        print(f"Total execution time: {total_time:.2f} seconds")
        
        return GroupChatResult(
            conversation_history=conversation_history,
            final_decision=final_decision,
            total_rounds=current_round,
            participants=[agent.name for agent in self.agents],
            total_execution_time=total_time,
            timestamp=datetime.now().isoformat()
        )
    
    def _synthesize_decision(self, conversation_history: List[Dict[str, str]]) -> str:
        """Synthesize final decision from conversation."""
        return f"Consensus decision based on {len(conversation_history)} discussion points"
