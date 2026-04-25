"""
Main evaluation orchestrator for Agent Evaluation Framework.

This module coordinates the evaluation process, managing test dataset
execution, metric calculation, result aggregation, and quality gate checks.
"""

import time
import json
from datetime import datetime
from pathlib import Path
from typing import Dict, List, Optional, Any
from concurrent.futures import ThreadPoolExecutor, as_completed

from config import EvaluationConfig
from datasets.dataset_manager import DatasetManager
from metrics.accuracy_metric import AccuracyMetric
from metrics.latency_metric import LatencyMetric
from metrics.cost_metric import CostMetric
from metrics.groundedness_metric import GroundednessMetric
from metrics.relevance_metric import RelevanceMetric
from metrics.f1_score_metric import F1ScoreMetric


class Evaluator:
    """Main evaluation orchestrator for AI agents.
    
    This class manages the evaluation pipeline:
    1. Load test dataset
    2. Run agent on each query
    3. Calculate metrics
    4. Aggregate results
    5. Check quality gates
    6. Generate reports
    """
    
    def __init__(self, config: EvaluationConfig):
        """Initialize evaluator with configuration.
        
        Args:
            config: Evaluation configuration instance
        """
        self.config = config
        self.config.validate()
        
        # Initialize dataset manager
        self.dataset_manager = DatasetManager(config.datasets_dir)
        
        # Initialize metrics
        self.metrics = {
            "accuracy": AccuracyMetric(),
            "latency": LatencyMetric(threshold=config.latency_threshold_seconds),
            "cost": CostMetric(
                input_cost_per_1m=config.cost_per_1m_input_tokens,
                output_cost_per_1m=config.cost_per_1m_output_tokens
            ),
        }
        
        # Add Azure AI Evaluation SDK metrics if enabled
        if config.enable_groundedness_metric:
            self.metrics["groundedness"] = GroundednessMetric(
                endpoint=config.ai_foundry_endpoint,
                deployment=config.ai_foundry_deployment
            )
        
        if config.enable_relevance_metric:
            self.metrics["relevance"] = RelevanceMetric(
                endpoint=config.ai_foundry_endpoint,
                deployment=config.ai_foundry_deployment
            )
        
        self.metrics["f1_score"] = F1ScoreMetric()
    
    def evaluate(
        self,
        dataset_name: str,
        agent_instance: Any,
        metrics: Optional[List[str]] = None,
        quality_gate: Optional[str] = None
    ) -> Dict[str, Any]:
        """Run comprehensive evaluation on agent.
        
        Args:
            dataset_name: Name of test dataset to use
            agent_instance: Agent instance to evaluate (must have .run(query) method)
            metrics: List of metric names to calculate (None = all metrics)
            quality_gate: Quality gate to check against (e.g., "production_ready")
            
        Returns:
            Dictionary containing evaluation results and metric scores
            
        Raises:
            ValueError: If dataset not found or agent invalid
        """
        print(f"🔍 Starting evaluation: {dataset_name}")
        print(f"📊 Agent: {agent_instance.__class__.__name__}")
        
        # Load test dataset
        dataset = self.dataset_manager.load_dataset(dataset_name)
        queries = dataset["queries"]
        print(f"📝 Loaded {len(queries)} test queries")
        
        # Determine which metrics to calculate
        metrics_to_run = metrics or list(self.metrics.keys())
        print(f"📈 Metrics: {', '.join(metrics_to_run)}")
        
        # Run agent on all queries with parallel processing
        print(f"\n⚙️  Running agent evaluation (parallel workers: {self.config.parallel_workers})...")
        agent_results = self._run_agent_parallel(agent_instance, queries)
        
        # Calculate metrics
        print(f"\n📊 Calculating metrics...")
        metric_results = {}
        
        for metric_name in metrics_to_run:
            if metric_name not in self.metrics:
                print(f"⚠️  Warning: Unknown metric '{metric_name}', skipping")
                continue
            
            print(f"  - Computing {metric_name}...")
            metric = self.metrics[metric_name]
            metric_results[metric_name] = metric.calculate(dataset, agent_results)
        
        # Aggregate results
        evaluation_results = {
            "evaluation_id": f"eval_{datetime.now().strftime('%Y-%m-%d_%H-%M-%S')}",
            "dataset": dataset_name,
            "timestamp": datetime.now().isoformat(),
            "agent_version": getattr(agent_instance, "version", "unknown"),
            "config": self.config.to_dict(),
            "metrics": metric_results,
            "query_count": len(queries),
            "agent_results": agent_results
        }
        
        # Check quality gate if specified
        if quality_gate:
            print(f"\n🔒 Checking quality gate: {quality_gate}")
            gate_result = self._check_quality_gate(metric_results, quality_gate)
            evaluation_results["quality_gate"] = gate_result
            
            if gate_result["passed"]:
                print(f"✅ Quality gate PASSED")
            else:
                print(f"❌ Quality gate FAILED")
                for failure in gate_result["failures"]:
                    print(f"   - {failure}")
        
        # Print summary
        self._print_summary(evaluation_results)
        
        return evaluation_results
    
    def _run_agent_parallel(self, agent: Any, queries: List[Dict]) -> List[Dict]:
        """Run agent on queries with parallel processing.
        
        Args:
            agent: Agent instance with .run(query) method
            queries: List of query dictionaries
            
        Returns:
            List of result dictionaries with responses and metadata
        """
        results = []
        
        with ThreadPoolExecutor(max_workers=self.config.parallel_workers) as executor:
            # Submit all queries
            future_to_query = {
                executor.submit(self._run_single_query, agent, query): query
                for query in queries
            }
            
            # Collect results as they complete
            completed = 0
            for future in as_completed(future_to_query):
                query = future_to_query[future]
                try:
                    result = future.result()
                    results.append(result)
                    completed += 1
                    
                    # Progress indicator
                    if completed % 10 == 0 or completed == len(queries):
                        print(f"   Progress: {completed}/{len(queries)} queries", end="\r")
                
                except Exception as e:
                    print(f"\n⚠️  Error on query '{query['id']}': {e}")
                    results.append({
                        "query_id": query["id"],
                        "error": str(e),
                        "response": None,
                        "latency": 0,
                        "tokens": {"input": 0, "output": 0}
                    })
        
        print()  # New line after progress indicator
        return results
    
    def _run_single_query(self, agent: Any, query: Dict) -> Dict:
        """Run agent on a single query and capture metrics.
        
        Args:
            agent: Agent instance
            query: Query dictionary with 'id' and 'query' fields
            
        Returns:
            Result dictionary with response and metadata
        """
        start_time = time.time()
        
        try:
            # Run agent
            response = agent.run(query["query"])
            latency = time.time() - start_time
            
            # Extract response text and token usage
            if isinstance(response, str):
                response_text = response
                tokens = {"input": 0, "output": 0}  # Unknown
            elif hasattr(response, "content"):
                response_text = response.content
                tokens = {
                    "input": getattr(response.usage, "prompt_tokens", 0),
                    "output": getattr(response.usage, "completion_tokens", 0)
                }
            else:
                response_text = str(response)
                tokens = {"input": 0, "output": 0}
            
            return {
                "query_id": query["id"],
                "query": query["query"],
                "expected": query.get("expected"),
                "response": response_text,
                "latency": latency,
                "tokens": tokens,
                "category": query.get("category"),
                "difficulty": query.get("difficulty")
            }
        
        except Exception as e:
            return {
                "query_id": query["id"],
                "query": query["query"],
                "error": str(e),
                "response": None,
                "latency": time.time() - start_time,
                "tokens": {"input": 0, "output": 0}
            }
    
    def _check_quality_gate(self, metrics: Dict, gate_name: str) -> Dict:
        """Check if metrics meet quality gate thresholds.
        
        Args:
            metrics: Calculated metric results
            gate_name: Quality gate name (e.g., "production_ready")
            
        Returns:
            Dictionary with passed status and failure details
        """
        gates = self.config.get_quality_gates()
        
        if gate_name not in gates:
            return {
                "passed": False,
                "gate": gate_name,
                "error": f"Unknown quality gate: {gate_name}"
            }
        
        gate = gates[gate_name]
        failures = []
        
        # Check accuracy
        if "accuracy" in metrics and "accuracy" in gate:
            if metrics["accuracy"]["score"] < gate["accuracy"]:
                failures.append(
                    f"Accuracy {metrics['accuracy']['score']:.1%} < {gate['accuracy']:.1%}"
                )
        
        # Check latency (p95)
        if "latency" in metrics and "latency_p95" in gate:
            if metrics["latency"]["p95"] > gate["latency_p95"]:
                failures.append(
                    f"Latency P95 {metrics['latency']['p95']:.2f}s > {gate['latency_p95']:.2f}s"
                )
        
        # Check cost per query
        if "cost" in metrics and "cost_per_query" in gate:
            if metrics["cost"]["per_query"] > gate["cost_per_query"]:
                failures.append(
                    f"Cost/query ${metrics['cost']['per_query']:.4f} > ${gate['cost_per_query']:.4f}"
                )
        
        # Check groundedness
        if "groundedness" in metrics and "groundedness" in gate:
            if metrics["groundedness"]["score"] < gate["groundedness"]:
                failures.append(
                    f"Groundedness {metrics['groundedness']['score']:.1%} < {gate['groundedness']:.1%}"
                )
        
        # Check relevance
        if "relevance" in metrics and "relevance" in gate:
            if metrics["relevance"]["score"] < gate["relevance"]:
                failures.append(
                    f"Relevance {metrics['relevance']['score']:.1%} < {gate['relevance']:.1%}"
                )
        
        # Check F1 score
        if "f1_score" in metrics and "f1_score" in gate:
            if metrics["f1_score"]["score"] < gate["f1_score"]:
                failures.append(
                    f"F1 Score {metrics['f1_score']['score']:.1%} < {gate['f1_score']:.1%}"
                )
        
        return {
            "passed": len(failures) == 0,
            "gate": gate_name,
            "thresholds": gate,
            "failures": failures
        }
    
    def _print_summary(self, results: Dict) -> None:
        """Print evaluation summary to console.
        
        Args:
            results: Evaluation results dictionary
        """
        print("\n" + "="*60)
        print("✅ EVALUATION COMPLETE")
        print("="*60)
        
        print(f"\n📋 Evaluation ID: {results['evaluation_id']}")
        print(f"📊 Dataset: {results['dataset']}")
        print(f"📝 Queries: {results['query_count']}")
        
        print("\n📈 Metrics Summary:")
        metrics = results["metrics"]
        
        if "accuracy" in metrics:
            acc = metrics["accuracy"]
            print(f"  - Accuracy: {acc['score']:.1%} ({acc['correct']}/{acc['total']})")
        
        if "latency" in metrics:
            lat = metrics["latency"]
            print(f"  - Latency: {lat['average']:.2f}s avg (p95: {lat['p95']:.2f}s)")
        
        if "cost" in metrics:
            cost = metrics["cost"]
            print(f"  - Cost: ${cost['total']:.4f} total (${cost['per_query']:.4f}/query)")
        
        if "groundedness" in metrics:
            ground = metrics["groundedness"]
            print(f"  - Groundedness: {ground['score']:.1%}")
        
        if "relevance" in metrics:
            rel = metrics["relevance"]
            print(f"  - Relevance: {rel['score']:.1%}")
        
        if "f1_score" in metrics:
            f1 = metrics["f1_score"]
            print(f"  - F1 Score: {f1['score']:.1%} (P:{f1['precision']:.1%} R:{f1['recall']:.1%})")
        
        print("\n" + "="*60)
    
    def save_results(self, results: Dict, output_path: Optional[Path] = None) -> Path:
        """Save evaluation results to JSON file.
        
        Args:
            results: Evaluation results dictionary
            output_path: Output file path (auto-generated if None)
            
        Returns:
            Path to saved results file
        """
        if output_path is None:
            filename = f"{results['dataset']}_{datetime.now().strftime('%Y-%m-%d_%H-%M-%S')}.json"
            output_path = self.config.results_dir / filename
        
        # Ensure parent directory exists
        output_path.parent.mkdir(parents=True, exist_ok=True)
        
        # Save results
        with open(output_path, 'w') as f:
            json.dump(results, f, indent=2, default=str)
        
        print(f"\n💾 Results saved: {output_path}")
        return output_path


class ABTestEvaluator:
    """A/B testing evaluator for comparing two agent versions."""
    
    def __init__(self, config: EvaluationConfig):
        """Initialize A/B test evaluator.
        
        Args:
            config: Evaluation configuration instance
        """
        self.evaluator = Evaluator(config)
    
    def compare(
        self,
        dataset_name: str,
        agent_a: Any,
        agent_b: Any,
        metrics: Optional[List[str]] = None
    ) -> Dict[str, Any]:
        """Compare two agent versions on same dataset.
        
        Args:
            dataset_name: Test dataset name
            agent_a: First agent version (baseline)
            agent_b: Second agent version (challenger)
            metrics: Metrics to compare
            
        Returns:
            Comparison results with winner determination
        """
        print("🔬 Starting A/B Test Comparison")
        print(f"   Agent A: {agent_a.__class__.__name__}")
        print(f"   Agent B: {agent_b.__class__.__name__}")
        print(f"   Dataset: {dataset_name}\n")
        
        # Evaluate both agents
        print("📊 Evaluating Agent A...")
        results_a = self.evaluator.evaluate(dataset_name, agent_a, metrics)
        
        print("\n📊 Evaluating Agent B...")
        results_b = self.evaluator.evaluate(dataset_name, agent_b, metrics)
        
        # Compare results
        comparison = self._compare_results(results_a, results_b)
        
        # Print comparison
        self._print_comparison(comparison)
        
        return comparison
    
    def _compare_results(self, results_a: Dict, results_b: Dict) -> Dict:
        """Compare two evaluation results.
        
        Args:
            results_a: Agent A evaluation results
            results_b: Agent B evaluation results
            
        Returns:
            Comparison dictionary with winner and differences
        """
        metrics_a = results_a["metrics"]
        metrics_b = results_b["metrics"]
        
        comparisons = {}
        score_a = 0
        score_b = 0
        
        # Compare each metric
        for metric_name in metrics_a.keys():
            if metric_name not in metrics_b:
                continue
            
            if metric_name == "accuracy":
                a_val = metrics_a[metric_name]["score"]
                b_val = metrics_b[metric_name]["score"]
                better = "b" if b_val > a_val else "a"
                delta = b_val - a_val
                if better == "b": score_b += 1
                else: score_a += 1
                
                comparisons[metric_name] = {
                    "agent_a": a_val,
                    "agent_b": b_val,
                    "delta": delta,
                    "better": better
                }
            
            elif metric_name == "latency":
                a_val = metrics_a[metric_name]["average"]
                b_val = metrics_b[metric_name]["average"]
                better = "b" if b_val < a_val else "a"  # Lower is better
                delta = b_val - a_val
                if better == "b": score_b += 1
                else: score_a += 1
                
                comparisons[metric_name] = {
                    "agent_a": a_val,
                    "agent_b": b_val,
                    "delta": delta,
                    "better": better
                }
            
            elif metric_name == "cost":
                a_val = metrics_a[metric_name]["per_query"]
                b_val = metrics_b[metric_name]["per_query"]
                better = "b" if b_val < a_val else "a"  # Lower is better
                delta = b_val - a_val
                if better == "b": score_b += 1
                else: score_a += 1
                
                comparisons[metric_name] = {
                    "agent_a": a_val,
                    "agent_b": b_val,
                    "delta": delta,
                    "better": better
                }
        
        # Determine winner
        if score_b > score_a:
            winner = "agent_b"
            confidence = score_b / (score_a + score_b)
        elif score_a > score_b:
            winner = "agent_a"
            confidence = score_a / (score_a + score_b)
        else:
            winner = "tie"
            confidence = 0.5
        
        return {
            "winner": winner,
            "confidence": confidence,
            "comparisons": comparisons,
            "agent_a": results_a,
            "agent_b": results_b
        }
    
    def _print_comparison(self, comparison: Dict) -> None:
        """Print A/B test comparison results.
        
        Args:
            comparison: Comparison results dictionary
        """
        print("\n" + "="*60)
        print("🏆 A/B TEST RESULTS")
        print("="*60)
        
        print(f"\nWinner: {comparison['winner'].upper()}")
        print(f"Confidence: {comparison['confidence']:.1%}")
        
        print("\n📊 Metric Comparison:")
        for metric, comp in comparison["comparisons"].items():
            a_val = comp["agent_a"]
            b_val = comp["agent_b"]
            delta = comp["delta"]
            better = comp["better"]
            
            symbol = "✅" if better == "b" else "❌"
            
            if metric == "accuracy":
                print(f"  {symbol} {metric}: A={a_val:.1%}  B={b_val:.1%}  (Δ{delta:+.1%})")
            elif metric == "latency":
                print(f"  {symbol} {metric}: A={a_val:.2f}s  B={b_val:.2f}s  (Δ{delta:+.2f}s)")
            elif metric == "cost":
                print(f"  {symbol} {metric}: A=${a_val:.4f}  B=${b_val:.4f}  (Δ${delta:+.4f})")
        
        print("\n" + "="*60)
