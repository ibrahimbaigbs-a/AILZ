"""
Group Chat Orchestration Example: Product Planning Collaboration

Demonstrates collaborative discussion where design, engineering,
and marketing agents discuss and reach consensus on new features.
"""

import asyncio
from orchestrators.group_chat_orchestrator import GroupChatOrchestrator


class DesignAgent:
    """Mock design agent for demonstration."""
    def __init__(self, name):
        self.name = name


class EngineeringAgent:
    """Mock engineering agent for demonstration."""
    def __init__(self, name):
        self.name = name


class MarketingAgent:
    """Mock marketing agent for demonstration."""
    def __init__(self, name):
        self.name = name


async def run_group_chat_example():
    """Execute group chat orchestration example."""
    
    # Create specialist agents
    agents = [
        DesignAgent(name="design_lead"),
        EngineeringAgent(name="tech_lead"),
        MarketingAgent(name="marketing_lead")
    ]
    
    # Create group chat orchestrator
    orchestrator = GroupChatOrchestrator(
        agents=agents,
        max_rounds=10,
        termination_condition=None  # Uses default consensus detection
    )
    
    # Start collaborative discussion
    result = await orchestrator.run(
        input_data={
            "task": "Plan new mobile app feature for user authentication"
        }
    )
    
    # Display conversation
    print(f"\n💬 Conversation History:")
    print("=" * 60)
    
    for msg in result.conversation_history[:6]:  # Show first 6 messages
        print(f"\nRound {msg['round']}: {msg['agent']}")
        print(msg['content'])
    
    print(f"\n📋 Final Decision:")
    print("=" * 60)
    print(result.final_decision)
    
    print(f"\n📊 Discussion Metrics:")
    print(f"Total rounds: {result.total_rounds}")
    print(f"Participants: {', '.join(result.participants)}")
    print(f"Duration: {result.total_execution_time:.2f} seconds")
    
    return result


if __name__ == "__main__":
    print("🚀 Group Chat Orchestration Example")
    print("=" * 60)
    
    result = asyncio.run(run_group_chat_example())
    
    print("\n✅ Example completed successfully!")
