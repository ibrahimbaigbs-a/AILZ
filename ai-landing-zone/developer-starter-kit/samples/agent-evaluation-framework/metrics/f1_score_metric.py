"""
F1 Score metric for classification tasks.

Calculates precision, recall, and F1 score for intent/category classification.
"""

from typing import Dict, List, Any
from collections import defaultdict


class F1ScoreMetric:
    """Calculate F1 score for classification tasks.
    
    F1 Score = 2 * (Precision * Recall) / (Precision + Recall)
    
    Where:
    - Precision = True Positives / (True Positives + False Positives)
    - Recall = True Positives / (True Positives + False Negatives)
    
    Used for:
    - Intent classification
    - Sentiment analysis
    - Category prediction
    """
    
    def __init__(self):
        """Initialize F1 score metric."""
        pass
    
    def calculate(self, dataset: Dict, agent_results: List[Dict]) -> Dict[str, Any]:
        """Calculate F1 score from agent results.
        
        Args:
            dataset: Test dataset with expected categories
            agent_results: Agent responses with predicted categories
            
        Returns:
            Dictionary with F1 score, precision, and recall
        """
        # Extract expected and predicted categories
        expected_categories = []
        predicted_categories = []
        
        # Create lookup map for expected categories
        expected_map = {q["id"]: q.get("category") for q in dataset["queries"]}
        
        for result in agent_results:
            query_id = result["query_id"]
            expected_cat = expected_map.get(query_id)
            predicted_cat = result.get("category")
            
            # Skip if no category information
            if expected_cat is None or predicted_cat is None:
                continue
            
            expected_categories.append(expected_cat)
            predicted_categories.append(predicted_cat)
        
        if not expected_categories:
            return {
                "score": 0.0,
                "precision": 0.0,
                "recall": 0.0,
                "support": 0
            }
        
        # Calculate metrics per category
        categories = set(expected_categories + predicted_categories)
        per_category_metrics = {}
        
        for category in categories:
            metrics = self._calculate_category_metrics(
                expected_categories,
                predicted_categories,
                category
            )
            per_category_metrics[category] = metrics
        
        # Calculate macro-averaged F1 (average across all categories)
        macro_precision = sum(m["precision"] for m in per_category_metrics.values()) / len(per_category_metrics)
        macro_recall = sum(m["recall"] for m in per_category_metrics.values()) / len(per_category_metrics)
        
        if macro_precision + macro_recall > 0:
            macro_f1 = 2 * (macro_precision * macro_recall) / (macro_precision + macro_recall)
        else:
            macro_f1 = 0.0
        
        return {
            "score": macro_f1,
            "precision": macro_precision,
            "recall": macro_recall,
            "support": len(expected_categories),
            "per_category": per_category_metrics
        }
    
    def _calculate_category_metrics(
        self,
        expected: List[str],
        predicted: List[str],
        category: str
    ) -> Dict[str, float]:
        """Calculate precision, recall, and F1 for a specific category.
        
        Args:
            expected: List of expected categories
            predicted: List of predicted categories
            category: Category to calculate metrics for
            
        Returns:
            Dictionary with precision, recall, and F1 for this category
        """
        true_positives = sum(
            1 for exp, pred in zip(expected, predicted)
            if exp == category and pred == category
        )
        
        false_positives = sum(
            1 for exp, pred in zip(expected, predicted)
            if exp != category and pred == category
        )
        
        false_negatives = sum(
            1 for exp, pred in zip(expected, predicted)
            if exp == category and pred != category
        )
        
        # Calculate precision
        if true_positives + false_positives > 0:
            precision = true_positives / (true_positives + false_positives)
        else:
            precision = 0.0
        
        # Calculate recall
        if true_positives + false_negatives > 0:
            recall = true_positives / (true_positives + false_negatives)
        else:
            recall = 0.0
        
        # Calculate F1
        if precision + recall > 0:
            f1 = 2 * (precision * recall) / (precision + recall)
        else:
            f1 = 0.0
        
        return {
            "precision": precision,
            "recall": recall,
            "f1": f1,
            "true_positives": true_positives,
            "false_positives": false_positives,
            "false_negatives": false_negatives
        }
