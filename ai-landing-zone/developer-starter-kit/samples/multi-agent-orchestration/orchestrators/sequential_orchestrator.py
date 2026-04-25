"""
Sequential Orchestrator

Executes agents in linear order where each agent's output
becomes the next agent's input.

Pattern: Agent A → Agent B → Agent C → Final Output
"""

import asyncio
from typing import List, Dict, Any, Optional
from dataclasses import dataclass
from datetime import datetime


@dataclass
class SequentialResult:
    """Result from sequential orchestration."""
    
    final_output: Any
    execution_order: List[str]
    agent_results: List[Dict[str, Any]]
    total_execution_time: float
    timestamp: str


class SequentialOrchestrator:
    """
    Orchestrates agents in sequential order.
    
    Each agent receives the output of the previous agent as input.
    Useful for linear workflows with clear dependencies.
    
    Example:
        orchestrator = SequentialOrchestrator(agents=[
            ResearchAgent(name="researcher"),
            WritingAgent(name="writer"),
            EditorAgent(name="editor")
        ])
        
        result = await orchestrator.run(
            input_data={"topic": "AI in Healthcare"}
        )
        
        print(result.final_output)
        print(f"Execution order: {result.execution_order}")
    """
    
    def __init__(
        self,
        agents: List[Any],
        enforce_order: bool = True,
        stop_on_error: bool = False
    ):
        """
        Initialize Sequential Orchestrator.
        
        Args:
            agents: List of agents to execute in order
            enforce_order: Strictly enforce sequential execution
            stop_on_error: Stop pipeline if any agent fails
        """
        self.agents = agents
        self.enforce_order = enforce_order
        self.stop_on_error = stop_on_error
    
    async def run(self, input_data: Dict[str, Any]) -> SequentialResult:
        """
        Execute agents sequentially.
        
        Args:
            input_data: Initial input data for first agent
        
        Returns:
            SequentialResult with final output and execution details
        """
        start_time = datetime.now()
        
        execution_order = []
        agent_results = []
        current_data = input_data
        
        print(f"\n🔄 Sequential Orchestration: Content Creation Pipeline")
        print("=" * 60)
        
        for idx, agent in enumerate(self.agents, 1):
            agent_name = agent.name
            execution_order.append(agent_name)
            
            print(f"\nStep {idx}/{len(self.agents)}: {agent.__class__.__name__}")
            
            try:
                # Execute agent with current data
                if hasattr(agent, 'run'):
                    # Determine appropriate parameters based on agent type
                    if agent.__class__.__name__ == "ResearchAgent":
                        result = await agent.run(
                            query=current_data.get("topic", current_data.get("query", str(current_data))),
                            context=current_data
                        )
                    elif agent.__class__.__name__ == "WritingAgent":
                        result = await agent.run(
                            research_data=current_data if isinstance(current_data, dict) and 'findings' in current_data else current_data,
                            requirements=input_data.get("topic", "Create content"),
                            context=current_data
                        )
                    elif agent.__class__.__name__ == "EditorAgent":
                        result = await agent.run(
                            draft_content=current_data.content if hasattr(current_data, 'content') else str(current_data),
                            original_sources=None,
                            context=current_data
                        )
                    else:
                        result = await agent.run(current_data)
                    
                    agent_results.append({
                        "agent": agent_name,
                        "result": result,
                        "execution_time": result.execution_time if hasattr(result, 'execution_time') else 0
                    })
                    
                    print(f"✅ {agent_name} completed in {result.execution_time if hasattr(result, 'execution_time') else 0:.2f}s")
                    
                    # Update current_data for next agent
                    current_data = result
                    
                else:
                    raise AttributeError(f"Agent {agent_name} does not have a 'run' method")
                    
            except Exception as e:
                print(f"❌ Error in {agent_name}: {str(e)}")
                
                if self.stop_on_error:
                    raise
                else:
                    # Continue with error result
                    agent_results.append({
                        "agent": agent_name,
                        "error": str(e),
                        "execution_time": 0
                    })
        
        total_time = (datetime.now() - start_time).total_seconds()
        
        print(f"\n📊 Pipeline Results:")
        print("=" * 60)
        print(f"Total execution time: {total_time:.2f} seconds")
        print(f"Pipeline efficiency: Sequential (no parallelization)")
        
        return SequentialResult(
            final_output=current_data,
            execution_order=execution_order,
            agent_results=agent_results,
            total_execution_time=total_time,
            timestamp=datetime.now().isoformat()
        )
