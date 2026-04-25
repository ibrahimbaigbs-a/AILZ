"""
Concurrent Orchestrator

Executes multiple agents simultaneously in parallel for
independent tasks.

Pattern: Input → [Agent A, Agent B, Agent C] → Combine Results
"""

import asyncio
from typing import List, Dict, Any
from dataclasses import dataclass
from datetime import datetime


@dataclass
class ConcurrentResult:
    """Result from concurrent orchestration."""
    
    combined_output: Dict[str, Any]
    agent_results: Dict[str, Any]
    total_execution_time: float
    time_saved: float
    timestamp: str


class ConcurrentOrchestrator:
    """
    Orchestrates agents to run in parallel.
    
    All agents execute simultaneously with the same input.
    Useful for independent tasks that can be parallelized.
    
    Example:
        orchestrator = ConcurrentOrchestrator(agents=[
            TranslatorAgent(name="spanish", target_language="Spanish"),
            TranslatorAgent(name="french", target_language="French"),
            TranslatorAgent(name="german", target_language="German")
        ])
        
        result = await orchestrator.run(
            input_data={"text": "Welcome to our platform!"}
        )
        
        print(result.combined_output)
        print(f"Time saved: {result.time_saved:.2f}s")
    """
    
    def __init__(
        self,
        agents: List[Any],
        max_concurrent: int = 5,
        timeout_seconds: int = 60
    ):
        """
        Initialize Concurrent Orchestrator.
        
        Args:
            agents: List of agents to execute concurrently
            max_concurrent: Maximum number of simultaneous agents
            timeout_seconds: Timeout for all agents to complete
        """
        self.agents = agents
        self.max_concurrent = max_concurrent
        self.timeout_seconds = timeout_seconds
    
    async def run(self, input_data: Dict[str, Any]) -> ConcurrentResult:
        """
        Execute agents concurrently.
        
        Args:
            input_data: Input data passed to all agents
        
        Returns:
            ConcurrentResult with combined outputs and performance metrics
        """
        start_time = datetime.now()
        
        print(f"\n⚡ Concurrent Orchestration: Multi-Language Translation")
        print("=" * 60)
        print(f"\n🌍 Translating to {len(self.agents)} languages in parallel...")
        
        # Create tasks for all agents
        tasks = []
        for agent in self.agents:
            if hasattr(agent, 'run'):
                # Determine input based on agent type
                if agent.__class__.__name__ == "TranslatorAgent":
                    task = agent.run(text=input_data.get("text", str(input_data)))
                else:
                    task = agent.run(input_data)
                tasks.append((agent.name, task))
        
        # Execute all tasks concurrently
        results = await asyncio.gather(
            *[task for _, task in tasks],
            return_exceptions=True
        )
        
        # Combine results
        agent_results = {}
        combined_output = {}
        individual_times = []
        
        for (agent_name, _), result in zip(tasks, results):
            if isinstance(result, Exception):
                print(f"❌ {agent_name}: Failed with error: {str(result)}")
                agent_results[agent_name] = {"error": str(result)}
            else:
                exec_time = result.execution_time if hasattr(result, 'execution_time') else 0
                individual_times.append(exec_time)
                
                print(f"✅ {agent_name}: Completed in {exec_time:.2f} seconds")
                
                agent_results[agent_name] = result
                
                # Extract relevant data for combined output
                if hasattr(result, 'translated_text'):
                    combined_output[agent_name] = result.translated_text
                else:
                    combined_output[agent_name] = result
        
        total_time = (datetime.now() - start_time).total_seconds()
        sequential_time = sum(individual_times)
        time_saved = max(0, sequential_time - total_time)
        
        print(f"\n📊 Results:")
        print("=" * 60)
        print(f"Total execution time: {total_time:.2f} seconds")
        print(f"Time saved vs sequential: {time_saved:.2f} seconds ({(time_saved/sequential_time*100) if sequential_time > 0 else 0:.0f}% faster)")
        print(f"Translations completed: {len([r for r in agent_results.values() if 'error' not in r])}/{len(self.agents)}")
        
        return ConcurrentResult(
            combined_output=combined_output,
            agent_results=agent_results,
            total_execution_time=total_time,
            time_saved=time_saved,
            timestamp=datetime.now().isoformat()
        )
