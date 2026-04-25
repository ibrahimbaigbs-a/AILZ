"""
Configuration management for Agent Evaluation Framework.

This module provides configuration loading, validation, and management
for evaluation settings including Azure AI Foundry credentials, metric
thresholds, and evaluation parameters.
"""

import os
from dataclasses import dataclass, field
from typing import Dict, List, Optional
from pathlib import Path


@dataclass
class EvaluationConfig:
    """Configuration for agent evaluation.
    
    Attributes:
        ai_foundry_endpoint: Azure AI Foundry project endpoint URL
        ai_foundry_deployment: Model deployment name (e.g., gpt-5.1)
        app_insights_connection_string: Application Insights connection string (optional)
        enable_groundedness_metric: Enable Azure AI Evaluation SDK for groundedness
        enable_relevance_metric: Enable Azure AI Evaluation SDK for relevance
        cost_per_1m_input_tokens: Cost per 1 million input tokens (USD)
        cost_per_1m_output_tokens: Cost per 1 million output tokens (USD)
        latency_threshold_seconds: Warning threshold for slow queries
        parallel_workers: Number of concurrent evaluation threads
        results_dir: Directory to save evaluation results
        datasets_dir: Directory containing test datasets
    """
    
    # Azure AI Foundry Settings (Required)
    ai_foundry_endpoint: str
    ai_foundry_deployment: str
    
    # Application Insights (Optional)
    app_insights_connection_string: Optional[str] = None
    
    # Metric Toggles
    enable_groundedness_metric: bool = True
    enable_relevance_metric: bool = True
    
    # Cost Settings (Default: GPT-5.1 pricing)
    cost_per_1m_input_tokens: float = 5.00
    cost_per_1m_output_tokens: float = 15.00
    
    # Performance Settings
    latency_threshold_seconds: float = 3.0
    parallel_workers: int = 5
    
    # Directory Settings
    results_dir: Path = field(default_factory=lambda: Path("results"))
    datasets_dir: Path = field(default_factory=lambda: Path("datasets/samples"))
    
    @classmethod
    def from_env(cls) -> "EvaluationConfig":
        """Load configuration from environment variables.
        
        Returns:
            EvaluationConfig instance populated from .env file
            
        Raises:
            ValueError: If required environment variables are missing
        """
        # Load required variables
        endpoint = os.getenv("AZURE_AI_FOUNDRY_ENDPOINT")
        deployment = os.getenv("AZURE_AI_FOUNDRY_DEPLOYMENT")
        
        if not endpoint:
            raise ValueError(
                "AZURE_AI_FOUNDRY_ENDPOINT is required. "
                "Set it in your .env file or environment."
            )
        
        if not deployment:
            raise ValueError(
                "AZURE_AI_FOUNDRY_DEPLOYMENT is required. "
                "Set it in your .env file or environment."
            )
        
        # Load optional variables
        app_insights = os.getenv("AZURE_APP_INSIGHTS_CONNECTION_STRING")
        
        enable_groundedness = os.getenv("ENABLE_GROUNDEDNESS_METRIC", "true").lower() == "true"
        enable_relevance = os.getenv("ENABLE_RELEVANCE_METRIC", "true").lower() == "true"
        
        cost_input = float(os.getenv("COST_PER_1M_INPUT_TOKENS", "5.00"))
        cost_output = float(os.getenv("COST_PER_1M_OUTPUT_TOKENS", "15.00"))
        
        latency_threshold = float(os.getenv("LATENCY_THRESHOLD_SECONDS", "3.0"))
        parallel_workers = int(os.getenv("PARALLEL_EVALUATION_WORKERS", "5"))
        
        results_dir = Path(os.getenv("RESULTS_DIR", "results"))
        datasets_dir = Path(os.getenv("DATASETS_DIR", "datasets/samples"))
        
        return cls(
            ai_foundry_endpoint=endpoint,
            ai_foundry_deployment=deployment,
            app_insights_connection_string=app_insights,
            enable_groundedness_metric=enable_groundedness,
            enable_relevance_metric=enable_relevance,
            cost_per_1m_input_tokens=cost_input,
            cost_per_1m_output_tokens=cost_output,
            latency_threshold_seconds=latency_threshold,
            parallel_workers=parallel_workers,
            results_dir=results_dir,
            datasets_dir=datasets_dir
        )
    
    def validate(self) -> None:
        """Validate configuration values.
        
        Raises:
            ValueError: If configuration values are invalid
        """
        # Validate endpoint format
        if not self.ai_foundry_endpoint.startswith("https://"):
            raise ValueError(
                f"Invalid endpoint format: {self.ai_foundry_endpoint}. "
                "Must start with 'https://'"
            )
        
        # Validate deployment name
        if not self.ai_foundry_deployment:
            raise ValueError("Deployment name cannot be empty")
        
        # Validate cost settings
        if self.cost_per_1m_input_tokens <= 0:
            raise ValueError(f"Invalid input token cost: {self.cost_per_1m_input_tokens}")
        
        if self.cost_per_1m_output_tokens <= 0:
            raise ValueError(f"Invalid output token cost: {self.cost_per_1m_output_tokens}")
        
        # Validate performance settings
        if self.latency_threshold_seconds <= 0:
            raise ValueError(f"Invalid latency threshold: {self.latency_threshold_seconds}")
        
        if self.parallel_workers < 1:
            raise ValueError(f"Invalid parallel workers: {self.parallel_workers}")
        
        # Create directories if they don't exist
        self.results_dir.mkdir(parents=True, exist_ok=True)
        self.datasets_dir.mkdir(parents=True, exist_ok=True)
    
    def get_model_pricing(self, model_name: Optional[str] = None) -> Dict[str, float]:
        """Get pricing information for a specific model.
        
        Args:
            model_name: Model deployment name (uses config default if None)
            
        Returns:
            Dictionary with 'input' and 'output' cost per 1M tokens
        """
        # Use configured model if none specified
        model = model_name or self.ai_foundry_deployment
        
        # Pricing catalog (as of December 2025)
        pricing_catalog = {
            # GPT-5.1 Series (Highest performance)
            "gpt-5.1": {"input": 5.00, "output": 15.00},
            "gpt-5.1-chat": {"input": 3.00, "output": 9.00},
            "gpt-5.1-codex": {"input": 4.00, "output": 12.00},
            
            # GPT-5 Series (Production recommended)
            "gpt-5": {"input": 3.00, "output": 9.00},
            "gpt-5-mini": {"input": 1.50, "output": 4.50},
            "gpt-5-nano": {"input": 0.75, "output": 2.25},
            "gpt-5-chat": {"input": 2.50, "output": 7.50},
            "gpt-5-pro": {"input": 4.00, "output": 12.00},
            
            # GPT-4.1 Series
            "gpt-4.1": {"input": 2.50, "output": 7.50},
            "gpt-4.1-mini": {"input": 1.00, "output": 3.00},
            "gpt-4.1-nano": {"input": 0.50, "output": 1.50},
            
            # o-series (Reasoning models)
            "o4-mini": {"input": 2.00, "output": 6.00},
            "o3": {"input": 3.50, "output": 10.50},
            "o3-mini": {"input": 1.75, "output": 5.25},
            "o3-pro": {"input": 4.50, "output": 13.50},
            
            # GPT-4o Series (Cost-effective)
            "gpt-4o": {"input": 2.50, "output": 7.50},
            "gpt-4o-mini": {"input": 0.15, "output": 0.45},
        }
        
        # Check if model has known pricing
        if model in pricing_catalog:
            return pricing_catalog[model]
        
        # Fall back to configured pricing for unknown models
        return {
            "input": self.cost_per_1m_input_tokens,
            "output": self.cost_per_1m_output_tokens
        }
    
    def get_quality_gates(self) -> Dict[str, Dict[str, float]]:
        """Get predefined quality gate thresholds.
        
        Returns:
            Dictionary of quality gate configurations with metric thresholds
        """
        return {
            "production_ready": {
                "accuracy": 0.90,           # ≥90% accuracy
                "latency_p95": 3.0,         # 95th percentile <3s
                "cost_per_query": 0.05,     # <$0.05 per query
                "groundedness": 0.85,       # ≥85% grounded
                "relevance": 0.85,          # ≥85% relevant
                "f1_score": 0.85            # ≥85% F1
            },
            "beta_ready": {
                "accuracy": 0.80,
                "latency_p95": 5.0,
                "cost_per_query": 0.10,
                "groundedness": 0.75,
                "relevance": 0.75,
                "f1_score": 0.75
            },
            "alpha_testing": {
                "accuracy": 0.70,
                "latency_p95": 8.0,
                "cost_per_query": 0.20,
                "groundedness": 0.65,
                "relevance": 0.65,
                "f1_score": 0.65
            }
        }
    
    def to_dict(self) -> Dict:
        """Convert configuration to dictionary.
        
        Returns:
            Dictionary representation of configuration
        """
        return {
            "ai_foundry_endpoint": self.ai_foundry_endpoint,
            "ai_foundry_deployment": self.ai_foundry_deployment,
            "app_insights_enabled": self.app_insights_connection_string is not None,
            "enable_groundedness_metric": self.enable_groundedness_metric,
            "enable_relevance_metric": self.enable_relevance_metric,
            "cost_per_1m_input_tokens": self.cost_per_1m_input_tokens,
            "cost_per_1m_output_tokens": self.cost_per_1m_output_tokens,
            "latency_threshold_seconds": self.latency_threshold_seconds,
            "parallel_workers": self.parallel_workers,
            "results_dir": str(self.results_dir),
            "datasets_dir": str(self.datasets_dir)
        }
