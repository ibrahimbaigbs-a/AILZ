using System.Text.RegularExpressions;
using HelloWorldAgent.Tools;

namespace HelloWorldAgent;

/// <summary>
/// Main agent class that handles conversation and tool calling.
/// This is the "brain" of the agent - it processes messages and decides when to use tools.
/// </summary>
public class Agent
{
    private readonly AgentConfig _config;
    private readonly List<IAgentTool> _tools;
    private readonly List<Message> _conversationHistory;
    private const int MaxHistoryLength = 10;

    /// <summary>
    /// Message structure for conversation history.
    /// </summary>
    public class Message
    {
        public string Role { get; set; } = string.Empty; // "user" or "assistant"
        public string Content { get; set; } = string.Empty;
        public DateTime Timestamp { get; set; } = DateTime.UtcNow;
    }

    public Agent(AgentConfig config)
    {
        _config = config ?? throw new ArgumentNullException(nameof(config));
        _conversationHistory = new List<Message>();

        // Register all available tools
        _tools = new List<IAgentTool>
        {
            new WeatherTool(),
            new CalculatorTool()
        };

        Console.WriteLine($"🔧 Registered {_tools.Count} tools: {string.Join(", ", _tools.Select(t => t.Name))}");
    }

    /// <summary>
    /// Main conversation loop - runs until user types 'exit'.
    /// </summary>
    public async Task RunAsync()
    {
        while (true)
        {
            // Get user input
            Console.Write("You: ");
            var userInput = Console.ReadLine();

            if (string.IsNullOrWhiteSpace(userInput))
            {
                continue;
            }

            // Check for exit command
            if (userInput.Trim().Equals("exit", StringComparison.OrdinalIgnoreCase))
            {
                Console.WriteLine("Agent: Goodbye! Thanks for chatting! 👋");
                break;
            }

            // Process the message and get response
            var response = await ProcessMessageAsync(userInput);

            // Display response
            Console.ForegroundColor = ConsoleColor.Green;
            Console.WriteLine($"Agent: {response}");
            Console.ResetColor();
            Console.WriteLine();
        }
    }

    /// <summary>
    /// Processes a user message and generates a response.
    /// Checks for tool calls and pattern-based responses.
    /// </summary>
    public async Task<string> ProcessMessageAsync(string userMessage)
    {
        // Add to conversation history
        AddToHistory("user", userMessage);

        // Check for special commands
        if (userMessage.Trim().Equals("help", StringComparison.OrdinalIgnoreCase))
        {
            return GetHelpMessage();
        }

        if (userMessage.Trim().Equals("clear", StringComparison.OrdinalIgnoreCase))
        {
            _conversationHistory.Clear();
            return "Conversation history cleared! 🧹";
        }

        if (userMessage.Trim().Equals("history", StringComparison.OrdinalIgnoreCase))
        {
            return GetHistoryMessage();
        }

        // Check for tool calls using pattern matching
        var toolResponse = await TryExecuteToolAsync(userMessage);
        if (toolResponse != null)
        {
            AddToHistory("assistant", toolResponse);
            return toolResponse;
        }

        // Check for simple pattern-based responses
        var patternResponse = GetPatternResponse(userMessage);
        if (patternResponse != null)
        {
            AddToHistory("assistant", patternResponse);
            return patternResponse;
        }

        // Default: Use AI model (Foundry Local or Azure AI)
        var aiResponse = await GetAIResponseAsync(userMessage);
        AddToHistory("assistant", aiResponse);
        return aiResponse;
    }

    /// <summary>
    /// Attempts to execute a tool based on user message patterns.
    /// Returns null if no tool matches.
    /// </summary>
    private async Task<string?> TryExecuteToolAsync(string message)
    {
        var lowerMessage = message.ToLower();

        // Weather tool pattern: "weather in [city]" or "what's the weather in [city]"
        if (lowerMessage.Contains("weather"))
        {
            var match = Regex.Match(message, @"weather\s+(?:in\s+)?([a-zA-Z\s]+)", RegexOptions.IgnoreCase);
            if (match.Success)
            {
                var city = match.Groups[1].Value.Trim();
                var weatherTool = _tools.OfType<WeatherTool>().FirstOrDefault();
                if (weatherTool != null)
                {
                    var result = await weatherTool.ExecuteAsync(city);
                    return $"🌤️ [Using Weather Tool] {result}";
                }
            }
        }

        // Calculator tool pattern: "calc [expression]" or "calculate [expression]"
        if (lowerMessage.StartsWith("calc ") || lowerMessage.StartsWith("calculate "))
        {
            var expression = message.Substring(message.IndexOf(' ') + 1).Trim();
            var calcTool = _tools.OfType<CalculatorTool>().FirstOrDefault();
            if (calcTool != null)
            {
                var result = await calcTool.ExecuteAsync(expression);
                return $"🔢 [Using Calculator Tool] {result}";
            }
        }

        return null;
    }

    /// <summary>
    /// Returns pattern-based responses for common queries.
    /// This provides fast responses without calling the AI model.
    /// </summary>
    private string? GetPatternResponse(string message)
    {
        var lowerMessage = message.ToLower();

        // Greetings
        if (Regex.IsMatch(lowerMessage, @"\b(hello|hi|hey|greetings)\b"))
        {
            return "Hi there! I'm your Hello World agent. How can I help you today? 😊";
        }

        // Farewells (besides 'exit')
        if (Regex.IsMatch(lowerMessage, @"\b(bye|goodbye|see you|farewell)\b"))
        {
            return "Goodbye! Feel free to chat with me anytime! 👋";
        }

        // Ask about name
        if (Regex.IsMatch(lowerMessage, @"what('?s|\s+is) your name"))
        {
            return "I'm the Hello World Agent, built with .NET and Microsoft Agent Framework! 🤖";
        }

        // Ask about capabilities
        if (Regex.IsMatch(lowerMessage, @"what can you do"))
        {
            return "I can chat with you, check the weather, and perform calculations! Try asking 'weather in Seattle' or 'calc 15 * 23'. Type 'help' for more commands.";
        }

        return null;
    }

    /// <summary>
    /// Gets AI-generated response using configured model (Foundry Local or Azure AI).
    /// </summary>
    private async Task<string> GetAIResponseAsync(string userMessage)
    {
        // This is a simplified version for demo purposes.
        // In production, you'd use Microsoft.Agents.AI.AzureAI SDK here.

        if (_config.FoundryLocal.Enabled)
        {
            // Simulate Foundry Local response
            return $"[Foundry Local - {_config.FoundryLocal.ModelName}] I'm a demo agent. " +
                   $"I heard you say: \"{userMessage}\". " +
                   "In a real implementation, this would call the Foundry Local API.";
        }
        else if (_config.AzureAI.Enabled)
        {
            // Simulate Azure AI response
            return $"[Azure AI - {_config.AzureAI.DeploymentName}] I'm a demo agent. " +
                   $"I heard you say: \"{userMessage}\". " +
                   "In a real implementation, this would call Azure AI Foundry.";
        }

        return "Configuration error: No AI backend is enabled.";
    }

    /// <summary>
    /// Returns help message with available commands.
    /// </summary>
    private string GetHelpMessage()
    {
        return @"
📖 Available Commands:
  help              - Show this help message
  exit              - Exit the agent
  clear             - Clear conversation history
  history           - Show conversation history

🔧 Available Tools:
  weather in [city] - Get weather for a city (e.g., 'weather in Seattle')
  calc [expression] - Calculate math expression (e.g., 'calc 15 * 23')

💡 Examples:
  - Hello!
  - What's the weather in New York?
  - Calculate 100 / 5
  - What can you do?
";
    }

    /// <summary>
    /// Returns formatted conversation history.
    /// </summary>
    private string GetHistoryMessage()
    {
        if (_conversationHistory.Count == 0)
        {
            return "No conversation history yet. Start chatting! 💬";
        }

        var history = "📜 Conversation History:\n";
        foreach (var msg in _conversationHistory)
        {
            var timestamp = msg.Timestamp.ToString("HH:mm:ss");
            var role = msg.Role == "user" ? "You" : "Agent";
            history += $"[{timestamp}] {role}: {msg.Content}\n";
        }

        return history;
    }

    /// <summary>
    /// Adds a message to conversation history with automatic pruning.
    /// </summary>
    private void AddToHistory(string role, string content)
    {
        _conversationHistory.Add(new Message
        {
            Role = role,
            Content = content,
            Timestamp = DateTime.UtcNow
        });

        // Keep only last N messages to prevent memory growth
        if (_conversationHistory.Count > MaxHistoryLength)
        {
            _conversationHistory.RemoveRange(0, _conversationHistory.Count - MaxHistoryLength);
        }
    }

    /// <summary>
    /// Gets current conversation history (for testing).
    /// </summary>
    public IReadOnlyList<Message> GetHistory() => _conversationHistory.AsReadOnly();
}
