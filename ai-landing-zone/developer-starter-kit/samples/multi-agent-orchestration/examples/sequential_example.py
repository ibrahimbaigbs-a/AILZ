"""
Sequential Orchestration Example: Content Creation Pipeline

Demonstrates linear agent execution where research → writing → editing
happen in sequence, with each agent building on the previous result.
"""

import asyncio
from agents.research_agent import ResearchAgent
from agents.writing_agent import WritingAgent
from agents.editor_agent import EditorAgent
from orchestrators.sequential_orchestrator import SequentialOrchestrator


async def run_sequential_example():
    """Execute sequential orchestration example."""
    
    # Create specialized agents
    researcher = ResearchAgent(
        name="researcher",
        max_results=5
    )
    
    writer = WritingAgent(
        name="writer",
        style="professional",
        tone="informative",
        max_words=500
    )
    
    editor = EditorAgent(
        name="editor",
        check_grammar=True,
        verify_facts=True,
        target_audience="technical professionals"
    )
    
    # Create orchestrator with agent pipeline
    orchestrator = SequentialOrchestrator(
        agents=[researcher, writer, editor],
        enforce_order=True,
        stop_on_error=False
    )
    
    # Execute pipeline
    result = await orchestrator.run(
        input_data={"topic": "The Future of AI in Healthcare"}
    )
    
    # Display results
    print(f"\n📄 Final Article:")
    print("=" * 60)
    
    if hasattr(result.final_output, 'final_content'):
        print(result.final_output.final_content)
        print(f"\n📝 Grammar corrections: {result.final_output.grammar_corrections}")
        print(f"📝 Style improvements: {result.final_output.style_improvements}")
    elif hasattr(result.final_output, 'content'):
        print(result.final_output.content)
        print(f"\nWord count: {result.final_output.word_count}")
    else:
        print(result.final_output)
    
    print(f"\n⏱️  Total pipeline time: {result.total_execution_time:.2f} seconds")
    print(f"📋 Execution order: {' → '.join(result.execution_order)}")
    
    return result


if __name__ == "__main__":
    print("🚀 Sequential Orchestration Example")
    print("=" * 60)
    
    result = asyncio.run(run_sequential_example())
    
    print("\n✅ Example completed successfully!")
