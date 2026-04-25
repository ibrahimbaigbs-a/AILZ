using HelloWorldAgent;
using Microsoft.Extensions.Configuration;

namespace HelloWorldAgent.Tests;

/// <summary>
/// Unit tests for the Agent class.
/// Tests conversation handling, tool calling, and message processing.
/// </summary>
public class AgentTests
{
    private Agent CreateTestAgent()
    {
        var config = new AgentConfig
        {
            FoundryLocal = new FoundryLocalConfig { Enabled = true, ModelName = "qwen2.5-0.5b" },
            AzureAI = new AzureAIConfig { Enabled = false }
        };
        return new Agent(config);
    }

    [Fact]
    public void Agent_Initializes_Successfully()
    {
        // Arrange & Act
        var agent = CreateTestAgent();

        // Assert
        Assert.NotNull(agent);
        Assert.Empty(agent.GetHistory());
    }

    [Fact]
    public async Task ProcessMessage_AddsToHistory()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        await agent.ProcessMessageAsync("Hello");

        // Assert
        var history = agent.GetHistory();
        Assert.Equal(2, history.Count); // User message + agent response
        Assert.Equal("user", history[0].Role);
        Assert.Equal("Hello", history[0].Content);
        Assert.Equal("assistant", history[1].Role);
    }

    [Fact]
    public async Task ProcessMessage_Help_ReturnsHelpMessage()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync("help");

        // Assert
        Assert.Contains("Available Commands", response);
        Assert.Contains("Available Tools", response);
    }

    [Fact]
    public async Task ProcessMessage_Clear_ClearsHistory()
    {
        // Arrange
        var agent = CreateTestAgent();
        await agent.ProcessMessageAsync("Hello");
        await agent.ProcessMessageAsync("How are you?");

        // Act
        await agent.ProcessMessageAsync("clear");

        // Assert
        var history = agent.GetHistory();
        Assert.Equal(2, history.Count); // Only 'clear' command and response
    }

    [Fact]
    public async Task ProcessMessage_History_ReturnsHistoryMessage()
    {
        // Arrange
        var agent = CreateTestAgent();
        await agent.ProcessMessageAsync("Hello");

        // Act
        var response = await agent.ProcessMessageAsync("history");

        // Assert
        Assert.Contains("Conversation History", response);
        Assert.Contains("Hello", response);
    }

    [Fact]
    public async Task ProcessMessage_Greeting_ReturnsGreeting()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync("Hello");

        // Assert
        Assert.Contains("Hi there", response, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public async Task ProcessMessage_AskName_ReturnsName()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync("What's your name?");

        // Assert
        Assert.Contains("Hello World Agent", response);
    }

    [Fact]
    public async Task ProcessMessage_AskCapabilities_ReturnsCapabilities()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync("What can you do?");

        // Assert
        Assert.Contains("chat", response, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("weather", response, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("calc", response, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public async Task ProcessMessage_WeatherQuery_CallsWeatherTool()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync("What's the weather in Seattle?");

        // Assert
        Assert.Contains("Weather Tool", response);
        Assert.Contains("Seattle", response);
        Assert.Contains("°F", response);
    }

    [Fact]
    public async Task ProcessMessage_CalculatorQuery_CallsCalculatorTool()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync("calc 15 * 23");

        // Assert
        Assert.Contains("Calculator Tool", response);
        Assert.Contains("345", response);
    }

    [Fact]
    public async Task ConversationHistory_LimitedToMaxLength()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act - Add more than MaxHistoryLength messages
        for (int i = 0; i < 15; i++)
        {
            await agent.ProcessMessageAsync($"Message {i}");
        }

        // Assert - History should be pruned
        var history = agent.GetHistory();
        Assert.True(history.Count <= 10); // MaxHistoryLength = 10
    }

    [Fact]
    public async Task ProcessMessage_EmptyMessage_DoesNotCrash()
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync("");

        // Assert
        Assert.NotNull(response);
    }

    [Theory]
    [InlineData("hello")]
    [InlineData("hi")]
    [InlineData("hey")]
    [InlineData("greetings")]
    public async Task ProcessMessage_GreetingVariations_AllRespond(string greeting)
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync(greeting);

        // Assert
        Assert.Contains("Hi", response, StringComparison.OrdinalIgnoreCase);
    }

    [Theory]
    [InlineData("weather in New York")]
    [InlineData("what's the weather in Tokyo")]
    [InlineData("WEATHER IN london")]
    public async Task ProcessMessage_WeatherVariations_AllCallTool(string query)
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync(query);

        // Assert
        Assert.Contains("Weather Tool", response);
    }

    [Theory]
    [InlineData("calc 10 + 5", "15")]
    [InlineData("calculate 100 / 4", "25")]
    [InlineData("calc 7 * 8", "56")]
    public async Task ProcessMessage_CalculatorVariations_AllCompute(string query, string expectedResult)
    {
        // Arrange
        var agent = CreateTestAgent();

        // Act
        var response = await agent.ProcessMessageAsync(query);

        // Assert
        Assert.Contains(expectedResult, response);
    }
}
