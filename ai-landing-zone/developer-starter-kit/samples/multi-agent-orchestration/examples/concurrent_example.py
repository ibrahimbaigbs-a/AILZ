"""
Concurrent Orchestration Example: Multi-Language Translation

Demonstrates parallel agent execution where 5 translators run
simultaneously to translate content to different languages.
"""

import asyncio
from agents.translator_agent import TranslatorAgent
from orchestrators.concurrent_orchestrator import ConcurrentOrchestrator


async def run_concurrent_example():
    """Execute concurrent orchestration example."""
    
    # Create translator agents for different languages
    translators = [
        TranslatorAgent(name="spanish_translator", target_language="Spanish"),
        TranslatorAgent(name="french_translator", target_language="French"),
        TranslatorAgent(name="german_translator", target_language="German"),
        TranslatorAgent(name="japanese_translator", target_language="Japanese"),
        TranslatorAgent(name="chinese_translator", target_language="Chinese")
    ]
    
    # Create orchestrator for parallel execution
    orchestrator = ConcurrentOrchestrator(
        agents=translators,
        max_concurrent=5,
        timeout_seconds=60
    )
    
    # Execute all translations simultaneously
    result = await orchestrator.run(
        input_data={"text": "Welcome to our platform! We're excited to have you here."}
    )
    
    # Display results
    print(f"\n🌐 Translations:")
    print("=" * 60)
    
    for agent_name, translated_text in result.combined_output.items():
        print(f"\n{agent_name.replace('_translator', '').title()}:")
        print(translated_text)
    
    print(f"\n⚡ Performance Metrics:")
    print(f"Time saved vs sequential: {result.time_saved:.2f} seconds")
    print(f"Parallel efficiency: {(result.time_saved / result.total_execution_time * 100):.0f}% faster" if result.total_execution_time > 0 else "")
    
    return result


if __name__ == "__main__":
    print("🚀 Concurrent Orchestration Example")
    print("=" * 60)
    
    result = asyncio.run(run_concurrent_example())
    
    print("\n✅ Example completed successfully!")
