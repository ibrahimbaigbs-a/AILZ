"""
Dataset manager for test dataset operations.

Provides CRUD operations for managing evaluation datasets.
"""

import json
from pathlib import Path
from typing import Dict, List, Optional
from datetime import datetime


class DatasetManager:
    """Manage test datasets for agent evaluation.
    
    Supports:
    - Creating new datasets
    - Loading existing datasets
    - Adding queries to datasets
    - Listing available datasets
    - Validating dataset format
    """
    
    def __init__(self, datasets_dir: Path = Path("datasets/samples")):
        """Initialize dataset manager.
        
        Args:
            datasets_dir: Directory containing dataset files
        """
        self.datasets_dir = Path(datasets_dir)
        self.datasets_dir.mkdir(parents=True, exist_ok=True)
    
    def create_dataset(
        self,
        name: str,
        queries: List[Dict],
        metadata: Optional[Dict] = None
    ) -> Path:
        """Create a new test dataset.
        
        Args:
            name: Dataset name (without .json extension)
            queries: List of query dictionaries
            metadata: Optional metadata (version, author, description)
            
        Returns:
            Path to created dataset file
            
        Raises:
            ValueError: If dataset already exists or queries are invalid
        """
        dataset_path = self.datasets_dir / f"{name}.json"
        
        if dataset_path.exists():
            raise ValueError(f"Dataset '{name}' already exists at {dataset_path}")
        
        # Validate queries
        self._validate_queries(queries)
        
        # Create dataset structure
        dataset = {
            "name": name,
            "version": metadata.get("version", "1.0") if metadata else "1.0",
            "created": metadata.get("created", datetime.now().strftime("%Y-%m-%d")) if metadata else datetime.now().strftime("%Y-%m-%d"),
            "author": metadata.get("author", "Unknown") if metadata else "Unknown",
            "description": metadata.get("description", "") if metadata else "",
            "queries": queries
        }
        
        # Save dataset
        with open(dataset_path, 'w') as f:
            json.dump(dataset, f, indent=2)
        
        print(f"✅ Created dataset: {dataset_path}")
        return dataset_path
    
    def load_dataset(self, name: str) -> Dict:
        """Load an existing dataset.
        
        Args:
            name: Dataset name (with or without .json extension)
            
        Returns:
            Dataset dictionary
            
        Raises:
            FileNotFoundError: If dataset doesn't exist
        """
        # Add .json extension if not present
        if not name.endswith(".json"):
            name = f"{name}.json"
        
        dataset_path = self.datasets_dir / name
        
        if not dataset_path.exists():
            raise FileNotFoundError(f"Dataset not found: {dataset_path}")
        
        with open(dataset_path, 'r') as f:
            dataset = json.load(f)
        
        return dataset
    
    def add_queries(self, name: str, queries: List[Dict]) -> None:
        """Add queries to an existing dataset.
        
        Args:
            name: Dataset name
            queries: List of query dictionaries to add
            
        Raises:
            FileNotFoundError: If dataset doesn't exist
            ValueError: If queries are invalid
        """
        # Load existing dataset
        dataset = self.load_dataset(name)
        
        # Validate new queries
        self._validate_queries(queries)
        
        # Add queries
        dataset["queries"].extend(queries)
        
        # Save updated dataset
        dataset_path = self.datasets_dir / f"{name}.json" if not name.endswith(".json") else self.datasets_dir / name
        
        with open(dataset_path, 'w') as f:
            json.dump(dataset, f, indent=2)
        
        print(f"✅ Added {len(queries)} queries to {name}")
    
    def list_datasets(self) -> List[str]:
        """List all available datasets.
        
        Returns:
            List of dataset names (without .json extension)
        """
        return [
            f.stem for f in self.datasets_dir.glob("*.json")
        ]
    
    def _validate_queries(self, queries: List[Dict]) -> None:
        """Validate query format.
        
        Args:
            queries: List of query dictionaries
            
        Raises:
            ValueError: If queries are invalid
        """
        if not queries:
            raise ValueError("Queries list cannot be empty")
        
        for i, query in enumerate(queries):
            if "id" not in query:
                raise ValueError(f"Query {i} missing 'id' field")
            
            if "query" not in query:
                raise ValueError(f"Query {i} missing 'query' field")
