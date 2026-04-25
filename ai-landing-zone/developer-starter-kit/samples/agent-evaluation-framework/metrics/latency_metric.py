"""
Latency metric for measuring agent response time.

Tracks response times and provides percentile statistics.
"""

from typing import Dict, List, Any
import numpy as np


class LatencyMetric:
    """Calculate latency metric for agent response times.
    
    Measures:
    - Average latency
    - Min/Max latency
    - Percentiles (p50, p95, p99)
    - Threshold violations
    """
    
    def __init__(self, threshold: float = 3.0):
        """Initialize latency metric.
        
        Args:
            threshold: Warning threshold in seconds
        """
        self.threshold = threshold
    
    def calculate(self, dataset: Dict, agent_results: List[Dict]) -> Dict[str, Any]:
        """Calculate latency metric from agent results.
        
        Args:
            dataset: Test dataset (not used for latency)
            agent_results: Agent responses with latency measurements
            
        Returns:
            Dictionary with latency statistics
        """
        latencies = [r["latency"] for r in agent_results if "latency" in r]
        
        if not latencies:
            return {
                "average": 0.0,
                "min": 0.0,
                "max": 0.0,
                "p50": 0.0,
                "p95": 0.0,
                "p99": 0.0,
                "threshold": self.threshold,
                "threshold_violations": 0,
                "count": 0
            }
        
        latencies_array = np.array(latencies)
        
        return {
            "average": float(np.mean(latencies_array)),
            "min": float(np.min(latencies_array)),
            "max": float(np.max(latencies_array)),
            "p50": float(np.percentile(latencies_array, 50)),
            "p95": float(np.percentile(latencies_array, 95)),
            "p99": float(np.percentile(latencies_array, 99)),
            "threshold": self.threshold,
            "threshold_violations": int(np.sum(latencies_array > self.threshold)),
            "count": len(latencies)
        }
