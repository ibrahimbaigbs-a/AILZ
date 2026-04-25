using HelloWorldAgent.Tools;

namespace HelloWorldAgent.Tests;

/// <summary>
/// Unit tests for agent tools (Weather, Calculator).
/// Tests tool execution, error handling, and edge cases.
/// </summary>
public class ToolTests
{
    [Fact]
    public async Task WeatherTool_ValidCity_ReturnsWeather()
    {
        // Arrange
        var tool = new WeatherTool();

        // Act
        var result = await tool.ExecuteAsync("Seattle");

        // Assert
        Assert.Contains("Seattle", result);
        Assert.Contains("°F", result);
        Assert.Contains("Humidity", result);
    }

    [Theory]
    [InlineData("New York")]
    [InlineData("London")]
    [InlineData("Tokyo")]
    [InlineData("Paris")]
    [InlineData("Sydney")]
    public async Task WeatherTool_MultipleValidCities_AllReturnWeather(string city)
    {
        // Arrange
        var tool = new WeatherTool();

        // Act
        var result = await tool.ExecuteAsync(city);

        // Assert
        Assert.Contains(city, result);
        Assert.Contains("°F", result);
    }

    [Fact]
    public async Task WeatherTool_InvalidCity_ReturnsErrorMessage()
    {
        // Arrange
        var tool = new WeatherTool();

        // Act
        var result = await tool.ExecuteAsync("InvalidCityXYZ");

        // Assert
        Assert.Contains("not available", result);
    }

    [Fact]
    public async Task WeatherTool_EmptyCity_ReturnsError()
    {
        // Arrange
        var tool = new WeatherTool();

        // Act
        var result = await tool.ExecuteAsync("");

        // Assert
        Assert.Contains("Error", result);
    }

    [Fact]
    public async Task WeatherTool_NoParameters_ReturnsError()
    {
        // Arrange
        var tool = new WeatherTool();

        // Act
        var result = await tool.ExecuteAsync();

        // Assert
        Assert.Contains("Error", result);
        Assert.Contains("city name", result, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public async Task WeatherTool_CaseInsensitive_ReturnsWeather()
    {
        // Arrange
        var tool = new WeatherTool();

        // Act
        var result1 = await tool.ExecuteAsync("seattle");
        var result2 = await tool.ExecuteAsync("SEATTLE");
        var result3 = await tool.ExecuteAsync("SeAtTlE");

        // Assert - All should return Seattle weather
        Assert.Contains("Seattle", result1);
        Assert.Contains("Seattle", result2);
        Assert.Contains("Seattle", result3);
    }

    [Fact]
    public async Task CalculatorTool_Addition_ComputesCorrectly()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("10 + 5");

        // Assert
        Assert.Contains("15", result);
    }

    [Fact]
    public async Task CalculatorTool_Subtraction_ComputesCorrectly()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("20 - 8");

        // Assert
        Assert.Contains("12", result);
    }

    [Fact]
    public async Task CalculatorTool_Multiplication_ComputesCorrectly()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("15 * 23");

        // Assert
        Assert.Contains("345", result);
    }

    [Fact]
    public async Task CalculatorTool_Division_ComputesCorrectly()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("100 / 4");

        // Assert
        Assert.Contains("25", result);
    }

    [Theory]
    [InlineData("2 + 3", "5")]
    [InlineData("10 - 4", "6")]
    [InlineData("7 * 8", "56")]
    [InlineData("50 / 2", "25")]
    [InlineData("(10 + 5) * 2", "30")]
    public async Task CalculatorTool_MultipleExpressions_AllComputeCorrectly(string expression, string expectedResult)
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync(expression);

        // Assert
        Assert.Contains(expectedResult, result);
    }

    [Fact]
    public async Task CalculatorTool_ComplexExpression_ComputesCorrectly()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("(100 + 50) / 2 - 10");

        // Assert
        Assert.Contains("65", result);
    }

    [Fact]
    public async Task CalculatorTool_EmptyExpression_ReturnsError()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("");

        // Assert
        Assert.Contains("Error", result);
    }

    [Fact]
    public async Task CalculatorTool_NoParameters_ReturnsError()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync();

        // Assert
        Assert.Contains("Error", result);
        Assert.Contains("expression", result, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public async Task CalculatorTool_InvalidCharacters_ReturnsError()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("10 + abc");

        // Assert
        Assert.Contains("Error", result);
        Assert.Contains("Invalid", result);
    }

    [Theory]
    [InlineData("System.IO.File.Delete(\"test.txt\")")]
    [InlineData("DROP TABLE users")]
    [InlineData("10; DELETE FROM users;")]
    public async Task CalculatorTool_MaliciousInput_ReturnsError(string maliciousExpression)
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync(maliciousExpression);

        // Assert
        Assert.Contains("Error", result);
    }

    [Fact]
    public async Task CalculatorTool_DecimalNumbers_ComputesCorrectly()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Act
        var result = await tool.ExecuteAsync("3.5 * 2");

        // Assert
        Assert.Contains("7", result);
    }

    [Fact]
    public void WeatherTool_HasCorrectName()
    {
        // Arrange
        var tool = new WeatherTool();

        // Assert
        Assert.Equal("weather", tool.Name);
    }

    [Fact]
    public void WeatherTool_HasDescription()
    {
        // Arrange
        var tool = new WeatherTool();

        // Assert
        Assert.False(string.IsNullOrEmpty(tool.Description));
        Assert.Contains("weather", tool.Description, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public void CalculatorTool_HasCorrectName()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Assert
        Assert.Equal("calculator", tool.Name);
    }

    [Fact]
    public void CalculatorTool_HasDescription()
    {
        // Arrange
        var tool = new CalculatorTool();

        // Assert
        Assert.False(string.IsNullOrEmpty(tool.Description));
        Assert.Contains("calculate", tool.Description, StringComparison.OrdinalIgnoreCase);
    }
}
