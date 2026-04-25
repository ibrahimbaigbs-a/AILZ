"""
Configuration management for Hello World Agent
"""

import os
from dataclasses import dataclass
from typing import Optional


@dataclass
class AgentConfig:
    """Agent configuration"""
    # Agent identity
    agent_name: str
    agent_version: str
    
    # Model configuration
    use_local: bool
    model_name: str
    endpoint: Optional[str]
    api_key: Optional[str]
    deployment_name: Optional[str]
    
    # Model parameters
    temperature: float
    max_tokens: int
    
    # Logging and tracing
    log_level: str
    enable_tracing: bool
    
    # Application Insights
    app_insights_connection_string: Optional[str]


def get_config() -> AgentConfig:
    """Load configuration from environment variables"""
    
    # Determine if using local or cloud
    use_local = os.getenv('FOUNDRY_LOCAL_ENABLED', 'true').lower() == 'true'
    
    if use_local:
        # Local Foundry configuration
        model_name = os.getenv('LOCAL_MODEL_NAME', 'qwen2.5-0.5b')
        endpoint = f"http://localhost:{os.getenv('LOCAL_PORT', '8080')}"
        api_key = None
        deployment_name = None
    else:
        # Azure AI Foundry configuration
        model_name = os.getenv('AZURE_AI_FOUNDRY_MODEL_DEPLOYMENT', 'gpt-4o-deployment')
        endpoint = os.getenv('AZURE_AI_FOUNDRY_ENDPOINT')
        api_key = os.getenv('AZURE_AI_FOUNDRY_API_KEY')
        deployment_name = model_name
        
        # Validate required Azure configuration
        if not endpoint:
            raise ValueError("AZURE_AI_FOUNDRY_ENDPOINT is required when FOUNDRY_LOCAL_ENABLED=false")
        if not api_key:
            raise ValueError("AZURE_AI_FOUNDRY_API_KEY is required when FOUNDRY_LOCAL_ENABLED=false")
    
    return AgentConfig(
        # Agent identity
        agent_name=os.getenv('AGENT_NAME', 'HelloWorldAgent'),
        agent_version=os.getenv('AGENT_VERSION', '1.0.0'),
        
        # Model configuration
        use_local=use_local,
        model_name=model_name,
        endpoint=endpoint,
        api_key=api_key,
        deployment_name=deployment_name,
        
        # Model parameters
        temperature=float(os.getenv('MODEL_TEMPERATURE', '0.7')),
        max_tokens=int(os.getenv('MODEL_MAX_TOKENS', '1000')),
        
        # Logging and tracing
        log_level=os.getenv('LOG_LEVEL', 'INFO'),
        enable_tracing=os.getenv('ENABLE_TRACING', 'false').lower() == 'true',
        
        # Application Insights
        app_insights_connection_string=os.getenv('AZURE_APP_INSIGHTS_CONNECTION_STRING')
    )


def validate_config(config: AgentConfig) -> bool:
    """Validate configuration"""
    if not config.use_local:
        if not config.endpoint:
            raise ValueError("Endpoint is required for cloud mode")
        if not config.api_key:
            raise ValueError("API key is required for cloud mode")
        if not config.deployment_name:
            raise ValueError("Deployment name is required for cloud mode")
    
    if config.temperature < 0 or config.temperature > 2:
        raise ValueError("Temperature must be between 0 and 2")
    
    if config.max_tokens < 1:
        raise ValueError("Max tokens must be positive")
    
    return True
