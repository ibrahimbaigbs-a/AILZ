using Microsoft.Extensions.Configuration;

namespace HelloWorldAgent;

/// <summary>
/// Configuration for the Hello World Agent.
/// Loads settings from appsettings.json, appsettings.Development.json, and environment variables.
/// </summary>
public class AgentConfig
{
    public FoundryLocalConfig FoundryLocal { get; set; } = new();
    public AzureAIConfig AzureAI { get; set; } = new();
    public ApplicationInsightsConfig ApplicationInsights { get; set; } = new();

    public AgentConfig()
    {
        // Default constructor for testing
    }

    public AgentConfig(IConfiguration configuration)
    {
        if (configuration == null)
        {
            throw new ArgumentNullException(nameof(configuration));
        }

        // Bind configuration sections to properties
        configuration.GetSection("FoundryLocal").Bind(FoundryLocal);
        configuration.GetSection("AzureAI").Bind(AzureAI);
        configuration.GetSection("ApplicationInsights").Bind(ApplicationInsights);
    }
}

/// <summary>
/// Configuration for Foundry Local (local development mode).
/// </summary>
public class FoundryLocalConfig
{
    /// <summary>
    /// Whether to use Foundry Local for testing.
    /// </summary>
    public bool Enabled { get; set; } = false;

    /// <summary>
    /// Name of the local model to use (e.g., "qwen2.5-0.5b").
    /// </summary>
    public string ModelName { get; set; } = "qwen2.5-0.5b";

    /// <summary>
    /// Foundry Local API endpoint (usually http://localhost:8080).
    /// </summary>
    public string Endpoint { get; set; } = "http://localhost:8080";
}

/// <summary>
/// Configuration for Azure AI Foundry (cloud mode).
/// </summary>
public class AzureAIConfig
{
    /// <summary>
    /// Whether to use Azure AI Foundry.
    /// </summary>
    public bool Enabled { get; set; } = false;

    /// <summary>
    /// Azure AI Foundry endpoint URL.
    /// Example: https://my-resource.openai.azure.com/
    /// </summary>
    public string Endpoint { get; set; } = string.Empty;

    /// <summary>
    /// Azure AI Foundry API key.
    /// Important: Store this in appsettings.Development.json or environment variables, never in code!
    /// </summary>
    public string ApiKey { get; set; } = string.Empty;

    /// <summary>
    /// Model deployment name (e.g., "gpt-4o", "gpt-35-turbo").
    /// </summary>
    public string DeploymentName { get; set; } = "gpt-4o";

    /// <summary>
    /// API version to use (default is latest stable).
    /// </summary>
    public string ApiVersion { get; set; } = "2024-02-01";
}

/// <summary>
/// Configuration for Application Insights telemetry (optional).
/// </summary>
public class ApplicationInsightsConfig
{
    /// <summary>
    /// Whether to enable Application Insights telemetry.
    /// </summary>
    public bool Enabled { get; set; } = false;

    /// <summary>
    /// Application Insights connection string.
    /// Example: InstrumentationKey=...;IngestionEndpoint=https://...
    /// </summary>
    public string ConnectionString { get; set; } = string.Empty;
}
