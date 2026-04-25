"""
Cost metric for calculating API usage costs.

Calculates costs based on token usage and model pricing.
"""

from typing import Dict, List, Any


class CostMetric:
    """Calculate cost metric based on token usage.
    
    Calculates:
    - Total cost (input + output tokens)
    - Cost per query
    - Token usage breakdown
    """
    
    def __init__(self, input_cost_per_1m: float = 5.00, output_cost_per_1m: float = 15.00):
        """Initialize cost metric.
        
        Args:
            input_cost_per_1m: Cost per 1 million input tokens (USD)
            output_cost_per_1m: Cost per 1 million output tokens (USD)
        """
        self.input_cost_per_1m = input_cost_per_1m
        self.output_cost_per_1m = output_cost_per_1m
    
    def calculate(self, dataset: Dict, agent_results: List[Dict]) -> Dict[str, Any]:
        """Calculate cost metric from agent results.
        
        Args:
            dataset: Test dataset (not used for cost)
            agent_results: Agent responses with token usage
            
        Returns:
            Dictionary with cost breakdown
        """
        total_input_tokens = 0
        total_output_tokens = 0
        query_count = 0
        
        for result in agent_results:
            tokens = result.get("tokens", {})
            total_input_tokens += tokens.get("input", 0)
            total_output_tokens += tokens.get("output", 0)
            query_count += 1
        
        # Calculate costs
        input_cost = (total_input_tokens / 1_000_000) * self.input_cost_per_1m
        output_cost = (total_output_tokens / 1_000_000) * self.output_cost_per_1m
        total_cost = input_cost + output_cost
        per_query_cost = total_cost / query_count if query_count > 0 else 0.0
        
        return {
            "total": total_cost,
            "per_query": per_query_cost,
            "input_tokens": total_input_tokens,
            "output_tokens": total_output_tokens,
            "breakdown": {
                "input_cost": input_cost,
                "output_cost": output_cost
            },
            "pricing": {
                "input_per_1m": self.input_cost_per_1m,
                "output_per_1m": self.output_cost_per_1m
            }
        }
