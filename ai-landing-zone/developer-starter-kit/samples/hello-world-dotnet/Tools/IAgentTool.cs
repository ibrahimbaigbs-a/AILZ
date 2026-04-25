namespace HelloWorldAgent.Tools;

/// <summary>
/// Interface that all agent tools must implement.
/// Tools are actions the agent can perform (like checking weather, searching, etc.).
/// </summary>
public interface IAgentTool
{
    /// <summary>
    /// Unique name for the tool (used to identify which tool to call).
    /// Example: "weather", "calculator", "search"
    /// </summary>
    string Name { get; }

    /// <summary>
    /// Description of what the tool does (helps the agent decide when to use it).
    /// </summary>
    string Description { get; }

    /// <summary>
    /// Execute the tool with the provided parameters.
    /// </summary>
    /// <param name="parameters">Input parameters for the tool (e.g., city name, search query).</param>
    /// <returns>Result of the tool execution.</returns>
    Task<string> ExecuteAsync(params object[] parameters);
}
