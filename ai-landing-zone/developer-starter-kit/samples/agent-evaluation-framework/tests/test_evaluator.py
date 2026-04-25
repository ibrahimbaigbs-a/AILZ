"""
Unit tests for the main Evaluator class.
"""

import pytest
from evaluator import Evaluator, ABTestEvaluator
from pathlib import Path
import json


class TestEvaluator:
    """Test cases for Evaluator class."""
    
    def test_evaluator_initialization(self, temp_config):
        """Test evaluator initialization with config."""
        evaluator = Evaluator(temp_config)
        
        assert evaluator.config == temp_config
        assert "accuracy" in evaluator.metrics
        assert "latency" in evaluator.metrics
        assert "cost" in evaluator.metrics
    
    def test_metric_toggles(self, temp_config):
        """Test metric toggles in configuration."""
        # Disable groundedness and relevance
        temp_config.enable_groundedness_metric = False
        temp_config.enable_relevance_metric = False
        
        evaluator = Evaluator(temp_config)
        
        assert "groundedness" not in evaluator.metrics
        assert "relevance" not in evaluator.metrics
    
    def test_run_single_query(self, temp_config, mock_agent_with_correct_answers, sample_dataset):
        """Test running agent on a single query."""
        evaluator = Evaluator(temp_config)
        query = sample_dataset["queries"][0]
        
        result = evaluator._run_single_query(mock_agent_with_correct_answers, query)
        
        assert result["query_id"] == "q1"
        assert result["response"] == "Paris"
        assert "latency" in result
        assert result["latency"] > 0
    
    def test_evaluate_with_correct_answers(self, temp_config, mock_agent_with_correct_answers, sample_dataset, tmp_path):
        """Test evaluation with all correct answers."""
        # Save dataset to temp directory
        dataset_path = temp_config.datasets_dir / "test-dataset.json"
        dataset_path.parent.mkdir(parents=True, exist_ok=True)
        
        with open(dataset_path, 'w') as f:
            json.dump(sample_dataset, f)
        
        evaluator = Evaluator(temp_config)
        results = evaluator.evaluate(
            dataset_name="test-dataset",
            agent_instance=mock_agent_with_correct_answers,
            metrics=["accuracy", "latency", "cost"]
        )
        
        assert results["metrics"]["accuracy"]["score"] == 1.0
        assert results["metrics"]["latency"]["count"] == 3
        assert results["metrics"]["cost"]["total"] >= 0
    
    def test_evaluate_with_mixed_answers(self, temp_config, mock_agent_with_mixed_answers, sample_dataset, tmp_path):
        """Test evaluation with mixed correct/incorrect answers."""
        # Save dataset
        dataset_path = temp_config.datasets_dir / "test-dataset.json"
        dataset_path.parent.mkdir(parents=True, exist_ok=True)
        
        with open(dataset_path, 'w') as f:
            json.dump(sample_dataset, f)
        
        evaluator = Evaluator(temp_config)
        results = evaluator.evaluate(
            dataset_name="test-dataset",
            agent_instance=mock_agent_with_mixed_answers,
            metrics=["accuracy"]
        )
        
        # Only q1 should be correct (Paris)
        assert results["metrics"]["accuracy"]["score"] < 1.0
        assert results["metrics"]["accuracy"]["correct"] >= 1
    
    def test_quality_gate_pass(self, temp_config, mock_agent_with_correct_answers, sample_dataset):
        """Test quality gate passing."""
        # Save dataset
        dataset_path = temp_config.datasets_dir / "test-dataset.json"
        dataset_path.parent.mkdir(parents=True, exist_ok=True)
        
        with open(dataset_path, 'w') as f:
            json.dump(sample_dataset, f)
        
        evaluator = Evaluator(temp_config)
        results = evaluator.evaluate(
            dataset_name="test-dataset",
            agent_instance=mock_agent_with_correct_answers,
            metrics=["accuracy", "latency"],
            quality_gate="beta_ready"  # Lower threshold
        )
        
        assert results["quality_gate"]["passed"] is True
    
    def test_quality_gate_fail(self, temp_config, mock_agent_with_mixed_answers, sample_dataset):
        """Test quality gate failing."""
        # Save dataset
        dataset_path = temp_config.datasets_dir / "test-dataset.json"
        dataset_path.parent.mkdir(parents=True, exist_ok=True)
        
        with open(dataset_path, 'w') as f:
            json.dump(sample_dataset, f)
        
        evaluator = Evaluator(temp_config)
        results = evaluator.evaluate(
            dataset_name="test-dataset",
            agent_instance=mock_agent_with_mixed_answers,
            metrics=["accuracy"],
            quality_gate="production_ready"  # High threshold (90%)
        )
        
        # Should fail because accuracy < 90%
        assert results["quality_gate"]["passed"] is False
    
    def test_save_results(self, temp_config, mock_agent_with_correct_answers, sample_dataset):
        """Test saving evaluation results."""
        # Save dataset
        dataset_path = temp_config.datasets_dir / "test-dataset.json"
        dataset_path.parent.mkdir(parents=True, exist_ok=True)
        
        with open(dataset_path, 'w') as f:
            json.dump(sample_dataset, f)
        
        evaluator = Evaluator(temp_config)
        results = evaluator.evaluate(
            dataset_name="test-dataset",
            agent_instance=mock_agent_with_correct_answers,
            metrics=["accuracy"]
        )
        
        # Save results
        output_path = evaluator.save_results(results)
        
        assert output_path.exists()
        
        # Load and verify
        with open(output_path, 'r') as f:
            loaded_results = json.load(f)
        
        assert loaded_results["dataset"] == "test-dataset"
        assert "metrics" in loaded_results


class TestABTestEvaluator:
    """Test cases for ABTestEvaluator class."""
    
    def test_ab_test_comparison(self, temp_config, mock_agent_with_correct_answers, mock_agent_with_mixed_answers, sample_dataset):
        """Test A/B testing comparison."""
        # Save dataset
        dataset_path = temp_config.datasets_dir / "test-dataset.json"
        dataset_path.parent.mkdir(parents=True, exist_ok=True)
        
        with open(dataset_path, 'w') as f:
            json.dump(sample_dataset, f)
        
        ab_test = ABTestEvaluator(temp_config)
        comparison = ab_test.compare(
            dataset_name="test-dataset",
            agent_a=mock_agent_with_mixed_answers,  # Lower accuracy
            agent_b=mock_agent_with_correct_answers,  # Higher accuracy
            metrics=["accuracy"]
        )
        
        assert comparison["winner"] == "agent_b"
        assert comparison["confidence"] > 0.5
    
    def test_ab_test_tie(self, temp_config, mock_agent_with_correct_answers, sample_dataset):
        """Test A/B testing with identical agents (tie)."""
        # Save dataset
        dataset_path = temp_config.datasets_dir / "test-dataset.json"
        dataset_path.parent.mkdir(parents=True, exist_ok=True)
        
        with open(dataset_path, 'w') as f:
            json.dump(sample_dataset, f)
        
        ab_test = ABTestEvaluator(temp_config)
        comparison = ab_test.compare(
            dataset_name="test-dataset",
            agent_a=mock_agent_with_correct_answers,
            agent_b=mock_agent_with_correct_answers,  # Same agent
            metrics=["accuracy"]
        )
        
        # Should be a tie or very close
        assert comparison["confidence"] <= 0.6  # Low confidence in winner
