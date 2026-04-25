"""
Search Tool - Semantic search using Azure AI Search
"""

import logging
from typing import Dict, Any, List
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient
from azure.search.documents.indexes.models import (
    SearchIndex,
    SimpleField,
    SearchableField,
    SearchField,
    SearchFieldDataType,
    VectorSearch,
    HnswAlgorithmConfiguration,
    VectorSearchProfile,
    SemanticConfiguration,
    SemanticSearch,
    SemanticPrioritizedFields,
    SemanticField
)
from azure.identity import AzureCredential
from azure.core.credentials import AzureKeyCredential

from config import AgentConfig

logger = logging.getLogger(__name__)


class SearchTool:
    """
    Tool for semantic search using Azure AI Search.
    
    Features:
    - Create and manage search indexes
    - Add documents with metadata
    - Semantic search with relevance scoring
    - Metadata filtering
    - Vector search support
    """
    
    name = "search_documents"
    description = "Search uploaded documents using semantic search"
    
    def __init__(self, config: AgentConfig, credential: AzureCredential):
        """Initialize the search tool."""
        self.config = config
        self.credential = credential
        
        if not config.search_endpoint:
            logger.warning("Search endpoint not configured - search features disabled")
            self.enabled = False
            return
        
        self.enabled = True
        
        # Initialize search clients
        self.index_client = SearchIndexClient(
            endpoint=config.search_endpoint,
            credential=credential
        )
        
        self.search_client = SearchClient(
            endpoint=config.search_endpoint,
            index_name=config.search_index_name,
            credential=credential
        )
        
        # Create index if it doesn't exist
        self._ensure_index_exists()
    
    def _ensure_index_exists(self):
        """Create search index if it doesn't exist."""
        try:
            # Check if index exists
            existing_indexes = [idx.name for idx in self.index_client.list_indexes()]
            
            if self.config.search_index_name not in existing_indexes:
                # Define index schema
                fields = [
                    SimpleField(name="id", type=SearchFieldDataType.String, key=True),
                    SearchableField(name="filename", type=SearchFieldDataType.String, sortable=True, filterable=True),
                    SearchableField(name="content", type=SearchFieldDataType.String),
                    SearchableField(name="summary", type=SearchFieldDataType.String),
                    SimpleField(name="document_type", type=SearchFieldDataType.String, filterable=True, facetable=True),
                    SimpleField(name="content_type", type=SearchFieldDataType.String, filterable=True),
                    SimpleField(name="size_bytes", type=SearchFieldDataType.Int64, sortable=True),
                    SimpleField(name="upload_date", type=SearchFieldDataType.DateTimeOffset, sortable=True, filterable=True),
                    SearchableField(name="extracted_entities", type=SearchFieldDataType.Collection(SearchFieldDataType.String)),
                ]
                
                # Create semantic configuration
                semantic_config = SemanticConfiguration(
                    name="default",
                    prioritized_fields=SemanticPrioritizedFields(
                        title_field=SemanticField(field_name="filename"),
                        content_fields=[SemanticField(field_name="content"), SemanticField(field_name="summary")]
                    )
                )
                
                # Create index
                index = SearchIndex(
                    name=self.config.search_index_name,
                    fields=fields,
                    semantic_search=SemanticSearch(configurations=[semantic_config])
                )
                
                self.index_client.create_index(index)
                logger.info(f"✅ Created search index: {self.config.search_index_name}")
        
        except Exception as e:
            logger.error(f"Failed to create search index: {e}")
            self.enabled = False
    
    async def add_document(self, document: Dict[str, Any]) -> bool:
        """
        Add a document to the search index.
        
        Args:
            document: Dictionary with document metadata:
                {
                    "id": str,
                    "filename": str,
                    "content": str,
                    "summary": str,
                    "document_type": str,
                    "content_type": str,
                    "size_bytes": int,
                    "upload_date": str (ISO format),
                    "extracted_entities": List[str]
                }
        
        Returns:
            True if successful
        """
        if not self.enabled:
            logger.warning("Search not enabled - skipping document indexing")
            return False
        
        try:
            result = self.search_client.upload_documents(documents=[document])
            logger.info(f"✅ Indexed document: {document.get('filename')}")
            return True
        
        except Exception as e:
            logger.error(f"Failed to index document: {e}")
            return False
    
    async def execute(self, query: str, top: int = 5, filters: str = None, **kwargs) -> Dict[str, Any]:
        """
        Search documents using semantic search.
        
        Args:
            query: Search query string
            top: Number of results to return (default: 5)
            filters: OData filter expression (optional)
            **kwargs: Additional search parameters
            
        Returns:
            Dictionary with search results:
            {
                "query": str,
                "results": List[Dict],
                "count": int
            }
        """
        if not self.enabled:
            return {
                "query": query,
                "results": [],
                "count": 0,
                "error": "Search not configured"
            }
        
        try:
            # Execute semantic search
            results = self.search_client.search(
                search_text=query,
                top=top,
                filter=filters,
                query_type="semantic",
                semantic_configuration_name="default",
                select=["id", "filename", "summary", "document_type", "content_type", "upload_date"]
            )
            
            # Convert results to list
            search_results = []
            for result in results:
                search_results.append({
                    "filename": result.get("filename"),
                    "summary": result.get("summary", "")[:200],
                    "document_type": result.get("document_type"),
                    "content_type": result.get("content_type"),
                    "upload_date": result.get("upload_date"),
                    "score": result.get("@search.score", 0.0)
                })
            
            logger.info(f"✅ Search '{query}' returned {len(search_results)} results")
            
            return {
                "query": query,
                "results": search_results,
                "count": len(search_results)
            }
        
        except Exception as e:
            logger.error(f"Search failed: {e}")
            return {
                "query": query,
                "results": [],
                "count": 0,
                "error": str(e)
            }
