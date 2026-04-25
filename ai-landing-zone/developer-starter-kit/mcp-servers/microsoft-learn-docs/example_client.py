"""
Example client for official Microsoft Learn MCP Remote Endpoint

This demonstrates how to use the official Microsoft Learn MCP endpoint
(https://learn.microsoft.com/api/mcp) in your AI agent applications.

Official endpoint provides:
- microsoft_docs_search: Search Microsoft Learn documentation
- microsoft_docs_fetch: Retrieve full article content in markdown
- microsoft_code_sample_search: Find code samples in specific languages

No local server deployment required - just configure your agent to use the remote endpoint!
"""

import asyncio
from agent_framework_azure_ai import MCPClient

# Configure remote Microsoft Learn MCP endpoint
MICROSOFT_LEARN_MCP_ENDPOINT = "https://learn.microsoft.com/api/mcp"

async def main():
    """Example usage of official Microsoft Learn MCP endpoint."""
    
    # Initialize MCP client with remote endpoint
    mcp_client = MCPClient(
        endpoint=MICROSOFT_LEARN_MCP_ENDPOINT,
        transport="http"  # HTTP transport for remote endpoints
    )
    
    print("=" * 80)
    print("Official Microsoft Learn MCP Endpoint - Example Client")
    print("=" * 80)
    print(f"\n🌐 Remote Endpoint: {MICROSOFT_LEARN_MCP_ENDPOINT}\n")
    
    # Example 1: Search Microsoft Learn documentation
    print("\n" + "=" * 80)
    print("Example 1: Search Azure Functions Documentation")
    print("=" * 80)
    
    search_result = await mcp_client.call_tool(
        "microsoft_docs_search",
        query="Azure Functions deployment best practices",
        product="azure",
        limit=5
    )
    
    print(f"\n✅ Found {len(search_result.get('results', []))} results:")
    for i, article in enumerate(search_result.get('results', [])[:3], 1):
        print(f"\n{i}. {article['title']}")
        print(f"   URL: {article['url']}")
        print(f"   Excerpt: {article['description'][:100]}...")
    
    # Example 2: Fetch full article content
    print("\n" + "=" * 80)
    print("Example 2: Fetch Full Article Content (Markdown)")
    print("=" * 80)
    
    if search_result.get('results'):
        first_url = search_result['results'][0]['url']
        print(f"\n📄 Fetching: {first_url}")
        
        article_content = await mcp_client.call_tool(
            "microsoft_docs_fetch",
            url=first_url
        )
        
        print(f"\n✅ Article content retrieved ({len(article_content['content'])} characters)")
        print(f"\nFirst 500 characters:")
        print(article_content['content'][:500])
        print("...")
    
    # Example 3: Search code samples
    print("\n" + "=" * 80)
    print("Example 3: Search Python Code Samples for Azure OpenAI")
    print("=" * 80)
    
    code_samples_result = await mcp_client.call_tool(
        "microsoft_code_sample_search",
        query="Azure OpenAI chat completion",
        language="python"
    )
    
    print(f"\n✅ Found {len(code_samples_result.get('samples', []))} code samples:")
    for i, sample in enumerate(code_samples_result.get('samples', [])[:2], 1):
        print(f"\n{i}. {sample['title']}")
        print(f"   URL: {sample['url']}")
        print(f"   Language: {sample['language']}")
        print(f"   Code snippet (first 200 chars):")
        print(f"   {sample['code'][:200]}...")
    
    print("\n" + "=" * 80)
    print("✅ All examples completed successfully!")
    print("=" * 80)
    print("\n💡 Tip: No local server needed - just use https://learn.microsoft.com/api/mcp")
    print("💡 No authentication required for read-only access to public docs")
    print("💡 Zero infrastructure cost - Microsoft manages everything!")

if __name__ == "__main__":
    # Run the examples
    asyncio.run(main())
