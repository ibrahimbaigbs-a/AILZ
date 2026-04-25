"""
Unit tests for DatasetManager class.
"""

import pytest
from datasets.dataset_manager import DatasetManager
from pathlib import Path
import json


class TestDatasetManager:
    """Test cases for DatasetManager."""
    
    def test_create_dataset(self, tmp_path):
        """Test creating a new dataset."""
        manager = DatasetManager(tmp_path)
        
        queries = [
            {"id": "q1", "query": "Test query 1", "expected": "Answer 1"},
            {"id": "q2", "query": "Test query 2", "expected": "Answer 2"}
        ]
        
        dataset_path = manager.create_dataset(
            name="test-dataset",
            queries=queries,
            metadata={"version": "1.0", "author": "Test"}
        )
        
        assert dataset_path.exists()
        assert dataset_path.name == "test-dataset.json"
    
    def test_create_duplicate_dataset(self, tmp_path):
        """Test error when creating duplicate dataset."""
        manager = DatasetManager(tmp_path)
        
        queries = [{"id": "q1", "query": "Test", "expected": "Answer"}]
        
        # Create first dataset
        manager.create_dataset("test-dataset", queries)
        
        # Try to create duplicate
        with pytest.raises(ValueError, match="already exists"):
            manager.create_dataset("test-dataset", queries)
    
    def test_load_dataset(self, tmp_path):
        """Test loading an existing dataset."""
        manager = DatasetManager(tmp_path)
        
        queries = [
            {"id": "q1", "query": "Test query", "expected": "Answer"}
        ]
        
        manager.create_dataset("test-dataset", queries)
        
        # Load dataset
        dataset = manager.load_dataset("test-dataset")
        
        assert dataset["name"] == "test-dataset"
        assert len(dataset["queries"]) == 1
        assert dataset["queries"][0]["id"] == "q1"
    
    def test_load_nonexistent_dataset(self, tmp_path):
        """Test error when loading non-existent dataset."""
        manager = DatasetManager(tmp_path)
        
        with pytest.raises(FileNotFoundError):
            manager.load_dataset("nonexistent-dataset")
    
    def test_add_queries(self, tmp_path):
        """Test adding queries to existing dataset."""
        manager = DatasetManager(tmp_path)
        
        # Create initial dataset
        initial_queries = [
            {"id": "q1", "query": "Query 1", "expected": "Answer 1"}
        ]
        manager.create_dataset("test-dataset", initial_queries)
        
        # Add more queries
        new_queries = [
            {"id": "q2", "query": "Query 2", "expected": "Answer 2"},
            {"id": "q3", "query": "Query 3", "expected": "Answer 3"}
        ]
        manager.add_queries("test-dataset", new_queries)
        
        # Verify
        dataset = manager.load_dataset("test-dataset")
        assert len(dataset["queries"]) == 3
    
    def test_list_datasets(self, tmp_path):
        """Test listing all datasets."""
        manager = DatasetManager(tmp_path)
        
        # Create multiple datasets
        queries = [{"id": "q1", "query": "Test", "expected": "Answer"}]
        
        manager.create_dataset("dataset-1", queries)
        manager.create_dataset("dataset-2", queries)
        manager.create_dataset("dataset-3", queries)
        
        # List datasets
        datasets = manager.list_datasets()
        
        assert len(datasets) == 3
        assert "dataset-1" in datasets
        assert "dataset-2" in datasets
        assert "dataset-3" in datasets
    
    def test_validate_queries_missing_id(self, tmp_path):
        """Test validation error for queries missing 'id' field."""
        manager = DatasetManager(tmp_path)
        
        invalid_queries = [
            {"query": "Test query", "expected": "Answer"}  # Missing 'id'
        ]
        
        with pytest.raises(ValueError, match="missing 'id' field"):
            manager.create_dataset("test-dataset", invalid_queries)
    
    def test_validate_queries_missing_query(self, tmp_path):
        """Test validation error for queries missing 'query' field."""
        manager = DatasetManager(tmp_path)
        
        invalid_queries = [
            {"id": "q1", "expected": "Answer"}  # Missing 'query'
        ]
        
        with pytest.raises(ValueError, match="missing 'query' field"):
            manager.create_dataset("test-dataset", invalid_queries)
    
    def test_validate_empty_queries(self, tmp_path):
        """Test validation error for empty queries list."""
        manager = DatasetManager(tmp_path)
        
        with pytest.raises(ValueError, match="cannot be empty"):
            manager.create_dataset("test-dataset", [])
