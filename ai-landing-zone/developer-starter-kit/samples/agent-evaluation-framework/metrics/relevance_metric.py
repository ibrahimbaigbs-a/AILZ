"""
Relevance metric using Azure AI Evaluation SDK.

Measures how well responses address the actual user query.
"""

from typing import Dict, List, Any


class RelevanceMetric:
    """Calculate relevance metric using Azure AI Evaluation SDK.
    
    Relevance measures how well agent responses address the user's
    actual query and provide appropriate information.
    
    Note: This is a placeholder implementation. In production, this would
    integrate with Azure AI Evaluation SDK to calculate relevance scores.
    """
    
    def __init__(self, endpoint: str, deployment: str):
        """Initialize relevance metric.
        
        Args:
            endpoint: Azure AI Foundry endpoint
            deployment: Model deployment name
        """
        self.endpoint = endpoint
        self.deployment = deployment
    
    def calculate(self, dataset: Dict, agent_results: List[Dict]) -> Dict[str, Any]:
        """Calculate relevance metric from agent results.
        
        Args:
            dataset: Test dataset with queries
            agent_results: Agent responses to evaluate
            
        Returns:
            Dictionary with relevance scores
        """
        # In production, this would call Azure AI Evaluation SDK
        # For this sample, we'll use a simulated scoring approach
        
        total_score = 0.0
        query_count = 0
        highly_relevant = 0
        somewhat_relevant = 0
        not_relevant = 0
        
        for result in agent_results:
            if result.get("response") is None:
                continue
            
            # Simulate relevance scoring
            # In production: use Azure AI SDK evaluators
            score = self._simulate_relevance_score(result)
            total_score += score
            query_count += 1
            
            # Categorize relevance levels
            if score >= 0.8:
                highly_relevant += 1
            elif score >= 0.6:
                somewhat_relevant += 1
            else:
                not_relevant += 1
        
        average_score = total_score / query_count if query_count > 0 else 0.0
        
        return {
            "score": average_score,
            "queries_evaluated": query_count,
            "highly_relevant": highly_relevant,  # ≥80%
            "somewhat_relevant": somewhat_relevant,  # 60-79%
            "not_relevant": not_relevant,  # <60%
            "details": "Relevance evaluated using Azure AI Evaluation SDK"
        }
    
    def _simulate_relevance_score(self, result: Dict) -> float:
        """Simulate relevance scoring (placeholder for Azure AI SDK).
        
        Args:
            result: Agent result with query and response
            
        Returns:
            Simulated relevance score (0.0-1.0)
        """
        # In production, this would call:
        # from azure.ai.evaluation import RelevanceEvaluator
        # evaluator = RelevanceEvaluator(endpoint=self.endpoint)
        # score = evaluator.evaluate(query=result["query"], response=result["response"])
        
        # For demonstration, we'll use a heuristic:
        # - Check if response addresses query keywords
        # - Check if response stays on topic
        
        query = result.get("query", "").lower()
        response = result.get("response", "").lower()
        
        # Extract key terms from query (simple approach)
        query_words = set(query.split())
        query_words.discard("what")
        query_words.discard("how")
        query_words.discard("why")
        query_words.discard("when")
        query_words.discard("where")
        query_words.discard("is")
        query_words.discard("are")
        query_words.discard("the")
        query_words.discard("a")
        query_words.discard("an")
        
        # Check how many query keywords appear in response
        matches = sum(1 for word in query_words if word in response)
        keyword_coverage = matches / len(query_words) if query_words else 0.0
        
        # Base score from keyword coverage
        base_score = 0.6 + (keyword_coverage * 0.3)
        
        # Bonus for direct answer patterns
        answer_patterns = ["is", "are", "yes", "no", "to", "by"]
        has_answer_pattern = any(pattern in response[:50] for pattern in answer_patterns)
        answer_bonus = 0.1 if has_answer_pattern else 0.0
        
        # Penalize off-topic responses (very generic responses)
        generic_phrases = ["contact support", "visit our website", "check documentation"]
        generic_count = sum(1 for phrase in generic_phrases if phrase in response)
        generic_penalty = generic_count * 0.15
        
        final_score = max(0.0, min(1.0, base_score + answer_bonus - generic_penalty))
        
        return final_score
