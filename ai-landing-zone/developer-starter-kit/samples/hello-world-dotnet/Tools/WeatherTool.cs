namespace HelloWorldAgent.Tools;

/// <summary>
/// Weather tool that provides weather information for cities.
/// This is a DEMO tool that returns mock data for learning purposes.
/// In production, you'd integrate with a real weather API.
/// </summary>
public class WeatherTool : IAgentTool
{
    public string Name => "weather";

    public string Description => "Get current weather information for a city";

    // Mock weather data for demonstration
    private readonly Dictionary<string, WeatherData> _mockData = new(StringComparer.OrdinalIgnoreCase)
    {
        { "Seattle", new WeatherData { Temperature = 65, Condition = "Partly Cloudy", Humidity = 75 } },
        { "New York", new WeatherData { Temperature = 72, Condition = "Sunny", Humidity = 60 } },
        { "London", new WeatherData { Temperature = 58, Condition = "Rainy", Humidity = 85 } },
        { "Tokyo", new WeatherData { Temperature = 70, Condition = "Clear", Humidity = 65 } },
        { "Paris", new WeatherData { Temperature = 68, Condition = "Cloudy", Humidity = 70 } },
        { "Sydney", new WeatherData { Temperature = 75, Condition = "Sunny", Humidity = 55 } },
        { "Berlin", new WeatherData { Temperature = 62, Condition = "Partly Cloudy", Humidity = 68 } },
        { "Mumbai", new WeatherData { Temperature = 85, Condition = "Humid", Humidity = 90 } },
        { "Toronto", new WeatherData { Temperature = 55, Condition = "Cloudy", Humidity = 72 } },
        { "Singapore", new WeatherData { Temperature = 88, Condition = "Humid", Humidity = 85 } }
    };

    public Task<string> ExecuteAsync(params object[] parameters)
    {
        if (parameters == null || parameters.Length == 0)
        {
            return Task.FromResult("❌ Error: Please provide a city name. Example: 'weather in Seattle'");
        }

        var city = parameters[0]?.ToString()?.Trim();
        
        if (string.IsNullOrEmpty(city))
        {
            return Task.FromResult("❌ Error: City name cannot be empty.");
        }

        // Look up weather data
        if (_mockData.TryGetValue(city, out var weather))
        {
            return Task.FromResult(
                $"The weather in {city} is {weather.Temperature}°F and {weather.Condition}. " +
                $"Humidity: {weather.Humidity}%.");
        }

        // City not found in mock data
        return Task.FromResult(
            $"Weather data for '{city}' is not available. " +
            $"Try one of these cities: {string.Join(", ", _mockData.Keys.Take(5))}");
    }

    /// <summary>
    /// Weather data structure.
    /// </summary>
    private class WeatherData
    {
        public int Temperature { get; set; }
        public string Condition { get; set; } = string.Empty;
        public int Humidity { get; set; }
    }
}
