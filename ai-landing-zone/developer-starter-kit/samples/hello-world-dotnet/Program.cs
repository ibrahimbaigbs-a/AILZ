using HelloWorldAgent;
using Microsoft.Extensions.Configuration;

namespace HelloWorldAgent;

/// <summary>
/// Entry point for the Hello World Agent.
/// This is the "main" function that starts when you run the program.
/// </summary>
class Program
{
    static async Task Main(string[] args)
    {
        Console.WriteLine("🤖 Hello World Agent Starting...\n");

        try
        {
            // Load configuration from appsettings.json and environment variables
            var configuration = BuildConfiguration();
            var config = new AgentConfig(configuration);

            // Validate configuration before starting
            ValidateConfiguration(config);

            // Create and initialize the agent
            var agent = new Agent(config);

            Console.WriteLine("✅ Agent initialized successfully!");
            Console.WriteLine("💡 Type 'help' for available commands, 'exit' to quit.\n");
            Console.WriteLine("---------------------------------------------------\n");

            // Run the agent (starts conversation loop)
            await agent.RunAsync();
        }
        catch (Exception ex)
        {
            Console.ForegroundColor = ConsoleColor.Red;
            Console.WriteLine($"❌ Error starting agent: {ex.Message}");
            Console.ResetColor();
            
            // Provide helpful troubleshooting hints
            Console.WriteLine("\n💡 Troubleshooting Tips:");
            Console.WriteLine("1. Check your appsettings.Development.json file exists");
            Console.WriteLine("2. Verify Foundry Local is running: foundrylocal status");
            Console.WriteLine("3. Ensure Azure credentials are correct (if using Azure mode)");
            Console.WriteLine("4. See README.md for detailed setup instructions");
            
            Environment.Exit(1);
        }
    }

    /// <summary>
    /// Builds configuration from multiple sources (JSON files, environment variables).
    /// </summary>
    private static IConfiguration BuildConfiguration()
    {
        var builder = new ConfigurationBuilder()
            .SetBasePath(Directory.GetCurrentDirectory())
            .AddJsonFile("appsettings.json", optional: false, reloadOnChange: true)
            .AddJsonFile("appsettings.Development.json", optional: true, reloadOnChange: true)
            .AddEnvironmentVariables();

        return builder.Build();
    }

    /// <summary>
    /// Validates configuration to provide early error detection.
    /// </summary>
    private static void ValidateConfiguration(AgentConfig config)
    {
        if (!config.FoundryLocal.Enabled && !config.AzureAI.Enabled)
        {
            throw new InvalidOperationException(
                "Either FoundryLocal or AzureAI must be enabled. " +
                "Check your appsettings.Development.json configuration.");
        }

        if (config.AzureAI.Enabled)
        {
            if (string.IsNullOrEmpty(config.AzureAI.Endpoint))
            {
                throw new InvalidOperationException(
                    "AzureAI.Endpoint is required when AzureAI is enabled.");
            }

            if (string.IsNullOrEmpty(config.AzureAI.ApiKey))
            {
                throw new InvalidOperationException(
                    "AzureAI.ApiKey is required when AzureAI is enabled.");
            }

            if (string.IsNullOrEmpty(config.AzureAI.DeploymentName))
            {
                throw new InvalidOperationException(
                    "AzureAI.DeploymentName is required when AzureAI is enabled.");
            }
        }

        if (config.FoundryLocal.Enabled && string.IsNullOrEmpty(config.FoundryLocal.ModelName))
        {
            throw new InvalidOperationException(
                "FoundryLocal.ModelName is required when FoundryLocal is enabled.");
        }
    }
}
