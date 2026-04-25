"""
Unit tests for evaluation metrics.
"""

import pytest
from metrics.accuracy_metric import AccuracyMetric
from metrics.latency_metric import LatencyMetric
from metrics.cost_metric import CostMetric
from metrics.groundedness_metric import GroundednessMetric
from metrics.relevance_metric import RelevanceMetric
from metrics.f1_score_metric import F1ScoreMetric


class TestAccuracyMetric:
    """Test cases for AccuracyMetric."""
    
    def test_perfect_accuracy(self, sample_dataset, sample_agent_results):
        """Test 100% accuracy when all answers are correct."""
        metric = AccuracyMetric()
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        assert result["score"] == 1.0  # 100% accuracy (fuzzy matching)
        assert result["total"] == 3
    
    def test_zero_accuracy(self, sample_dataset):
        """Test 0% accuracy when all answers are wrong."""
        wrong_results = [
            {
                "query_id": "q1",
                "query": "What is the capital of France?",
                "expected": "Paris",
                "response": "London",
                "latency": 1.0,
                "tokens": {"input": 10, "output": 5}
            },
            {
                "query_id": "q2",
                "query": "What is 2+2?",
                "expected": "4",
                "response": "5",
                "latency": 1.0,
                "tokens": {"input": 8, "output": 3}
            }
        ]
        
        metric = AccuracyMetric()
        result = metric.calculate(sample_dataset, wrong_results)
        
        assert result["score"] == 0.0
        assert result["correct"] == 0
    
    def test_partial_accuracy(self, sample_dataset):
        """Test partial accuracy with some correct answers."""
        mixed_results = [
            {
                "query_id": "q1",
                "response": "Paris",  # Correct
            },
            {
                "query_id": "q2",
                "response": "5",  # Incorrect
            },
            {
                "query_id": "q3",
                "response": "I don't know",  # Incorrect
            }
        ]
        
        metric = AccuracyMetric()
        result = metric.calculate(sample_dataset, mixed_results)
        
        assert result["correct"] == 1
        assert result["total"] == 3
        assert result["score"] == pytest.approx(1/3, rel=0.01)
    
    def test_case_insensitive_matching(self, sample_dataset):
        """Test case-insensitive matching (default behavior)."""
        results = [
            {"query_id": "q1", "response": "paris"},  # Lowercase
            {"query_id": "q2", "response": "4"},
            {"query_id": "q3", "response": "42"}
        ]
        
        metric = AccuracyMetric(case_sensitive=False)
        result = metric.calculate(sample_dataset, results)
        
        assert result["correct"] == 3  # All should match


class TestLatencyMetric:
    """Test cases for LatencyMetric."""
    
    def test_latency_statistics(self, sample_dataset, sample_agent_results):
        """Test latency statistic calculations."""
        metric = LatencyMetric(threshold=3.0)
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        assert result["count"] == 3
        assert result["min"] == 0.8
        assert result["max"] == 2.1
        assert result["average"] == pytest.approx(1.367, rel=0.01)
    
    def test_threshold_violations(self, sample_dataset):
        """Test detection of latency threshold violations."""
        slow_results = [
            {"query_id": "q1", "latency": 5.0},  # Exceeds threshold
            {"query_id": "q2", "latency": 2.0},  # OK
            {"query_id": "q3", "latency": 4.0}   # Exceeds threshold
        ]
        
        metric = LatencyMetric(threshold=3.0)
        result = metric.calculate(sample_dataset, slow_results)
        
        assert result["threshold_violations"] == 2
    
    def test_percentile_calculations(self, sample_dataset):
        """Test percentile calculations."""
        results = [
            {"query_id": "q1", "latency": 1.0},
            {"query_id": "q2", "latency": 2.0},
            {"query_id": "q3", "latency": 3.0}
        ]
        
        metric = LatencyMetric()
        result = metric.calculate(sample_dataset, results)
        
        assert result["p50"] == 2.0  # Median
        assert result["p95"] >= 2.9  # 95th percentile


class TestCostMetric:
    """Test cases for CostMetric."""
    
    def test_cost_calculation(self, sample_dataset, sample_agent_results):
        """Test cost calculation from token usage."""
        metric = CostMetric(input_cost_per_1m=5.00, output_cost_per_1m=15.00)
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        # Total tokens: input=30, output=23
        expected_input_cost = (30 / 1_000_000) * 5.00
        expected_output_cost = (23 / 1_000_000) * 15.00
        expected_total = expected_input_cost + expected_output_cost
        
        assert result["input_tokens"] == 30
        assert result["output_tokens"] == 23
        assert result["total"] == pytest.approx(expected_total, rel=0.01)
    
    def test_per_query_cost(self, sample_dataset, sample_agent_results):
        """Test per-query cost calculation."""
        metric = CostMetric(input_cost_per_1m=5.00, output_cost_per_1m=15.00)
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        expected_per_query = result["total"] / 3
        assert result["per_query"] == pytest.approx(expected_per_query, rel=0.01)
    
    def test_cost_breakdown(self, sample_dataset, sample_agent_results):
        """Test cost breakdown by input/output tokens."""
        metric = CostMetric(input_cost_per_1m=5.00, output_cost_per_1m=15.00)
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        assert "breakdown" in result
        assert "input_cost" in result["breakdown"]
        assert "output_cost" in result["breakdown"]
        assert result["breakdown"]["input_cost"] + result["breakdown"]["output_cost"] == pytest.approx(result["total"], rel=0.01)


class TestGroundednessMetric:
    """Test cases for GroundednessMetric."""
    
    def test_groundedness_calculation(self, sample_dataset, sample_agent_results):
        """Test groundedness score calculation."""
        metric = GroundednessMetric(
            endpoint="https://test.westus.api.azureml.ms",
            deployment="gpt-test"
        )
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        assert "score" in result
        assert 0.0 <= result["score"] <= 1.0
        assert result["queries_evaluated"] == 3
    
    def test_confidence_categorization(self, sample_dataset, sample_agent_results):
        """Test confidence level categorization."""
        metric = GroundednessMetric(
            endpoint="https://test.westus.api.azureml.ms",
            deployment="gpt-test"
        )
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        total_categorized = (
            result["high_confidence"] +
            result["medium_confidence"] +
            result["low_confidence"]
        )
        
        assert total_categorized == result["queries_evaluated"]


class TestRelevanceMetric:
    """Test cases for RelevanceMetric."""
    
    def test_relevance_calculation(self, sample_dataset, sample_agent_results):
        """Test relevance score calculation."""
        metric = RelevanceMetric(
            endpoint="https://test.westus.api.azureml.ms",
            deployment="gpt-test"
        )
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        assert "score" in result
        assert 0.0 <= result["score"] <= 1.0
        assert result["queries_evaluated"] == 3
    
    def test_relevance_categorization(self, sample_dataset, sample_agent_results):
        """Test relevance level categorization."""
        metric = RelevanceMetric(
            endpoint="https://test.westus.api.azureml.ms",
            deployment="gpt-test"
        )
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        total_categorized = (
            result["highly_relevant"] +
            result["somewhat_relevant"] +
            result["not_relevant"]
        )
        
        assert total_categorized == result["queries_evaluated"]


class TestF1ScoreMetric:
    """Test cases for F1ScoreMetric."""
    
    def test_perfect_f1_score(self, sample_dataset, sample_agent_results):
        """Test F1 score when all categories are correct."""
        metric = F1ScoreMetric()
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        assert result["score"] == 1.0
        assert result["precision"] == 1.0
        assert result["recall"] == 1.0
    
    def test_f1_with_errors(self, sample_dataset):
        """Test F1 score with classification errors."""
        mixed_results = [
            {"query_id": "q1", "category": "geography"},  # Correct
            {"query_id": "q2", "category": "science"},    # Wrong (should be math)
            {"query_id": "q3", "category": "philosophy"}  # Correct
        ]
        
        metric = F1ScoreMetric()
        result = metric.calculate(sample_dataset, mixed_results)
        
        assert result["score"] < 1.0  # Not perfect
        assert "per_category" in result
    
    def test_per_category_metrics(self, sample_dataset, sample_agent_results):
        """Test per-category precision and recall."""
        metric = F1ScoreMetric()
        result = metric.calculate(sample_dataset, sample_agent_results)
        
        assert "per_category" in result
        
        for category, metrics in result["per_category"].items():
            assert "precision" in metrics
            assert "recall" in metrics
            assert "f1" in metrics
            assert 0.0 <= metrics["precision"] <= 1.0
            assert 0.0 <= metrics["recall"] <= 1.0
            assert 0.0 <= metrics["f1"] <= 1.0
