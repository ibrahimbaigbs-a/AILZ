"""
Accuracy metric for evaluating response correctness.

Measures the percentage of agent responses that match expected answers.
"""

from typing import Dict, List, Any
from difflib import SequenceMatcher


class AccuracyMetric:
    """Calculate accuracy metric for agent responses.
    
    Accuracy = (Number of Correct Responses) / (Total Queries)
    
    Supports:
    - Exact match (case-sensitive)
    - Fuzzy match (similarity threshold)
    - Case-insensitive match
    """
    
    def __init__(self, similarity_threshold: float = 0.9, case_sensitive: bool = False):
        """Initialize accuracy metric.
        
        Args:
            similarity_threshold: Minimum similarity for fuzzy matching (0.0-1.0)
            case_sensitive: Whether to use case-sensitive comparison
        """
        self.similarity_threshold = similarity_threshold
        self.case_sensitive = case_sensitive
    
    def calculate(self, dataset: Dict, agent_results: List[Dict]) -> Dict[str, Any]:
        """Calculate accuracy metric from agent results.
        
        Args:
            dataset: Test dataset with expected answers
            agent_results: Agent responses for each query
            
        Returns:
            Dictionary with accuracy score and details
        """
        correct = 0
        total = 0
        details = []
        
        # Create lookup map for expected answers
        expected_map = {q["id"]: q.get("expected") for q in dataset["queries"]}
        
        for result in agent_results:
            query_id = result["query_id"]
            expected = expected_map.get(query_id)
            actual = result.get("response")
            
            # Skip if no expected answer or response failed
            if expected is None or actual is None:
                continue
            
            total += 1
            
            # Check if response is correct
            is_correct = self._is_match(expected, actual)
            
            if is_correct:
                correct += 1
            
            details.append({
                "query_id": query_id,
                "expected": expected,
                "actual": actual,
                "correct": is_correct,
                "similarity": self._calculate_similarity(expected, actual)
            })
        
        score = correct / total if total > 0 else 0.0
        
        return {
            "score": score,
            "correct": correct,
            "total": total,
            "details": details
        }
    
    def _is_match(self, expected: str, actual: str) -> bool:
        """Check if actual response matches expected answer.
        
        Args:
            expected: Expected answer
            actual: Actual response
            
        Returns:
            True if match, False otherwise
        """
        # Normalize case if not case-sensitive
        if not self.case_sensitive:
            expected = expected.lower()
            actual = actual.lower()
        
        # Exact match
        if expected == actual:
            return True
        
        # Fuzzy match using similarity threshold
        similarity = self._calculate_similarity(expected, actual)
        return similarity >= self.similarity_threshold
    
    def _calculate_similarity(self, str1: str, str2: str) -> float:
        """Calculate similarity between two strings.
        
        Args:
            str1: First string
            str2: Second string
            
        Returns:
            Similarity score (0.0-1.0)
        """
        if not self.case_sensitive:
            str1 = str1.lower()
            str2 = str2.lower()
        
        return SequenceMatcher(None, str1, str2).ratio()
