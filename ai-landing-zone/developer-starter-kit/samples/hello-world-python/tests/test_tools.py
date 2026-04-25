"""
Unit tests for agent tools
"""

import pytest
from tools import WeatherTool, CalculatorTool, SearchTool, get_available_tools


class TestWeatherTool:
    """Test WeatherTool"""
    
    @pytest.fixture
    def weather_tool(self):
        """Create WeatherTool instance"""
        return WeatherTool()
    
    def test_tool_initialization(self, weather_tool):
        """Test tool initializes correctly"""
        assert weather_tool.name == "weather"
        assert weather_tool.description is not None
        assert len(weather_tool.conditions) > 0
    
    def test_get_weather_valid_city(self, weather_tool):
        """Test getting weather for valid city"""
        result = weather_tool.execute(city="Seattle")
        assert "seattle" in result.lower()
        assert "temperature" in result.lower()
        assert "°F" in result
    
    def test_get_weather_different_cities(self, weather_tool):
        """Test getting weather for different cities"""
        cities = ["New York", "London", "Tokyo", "Sydney"]
        for city in cities:
            result = weather_tool.execute(city=city)
            assert city.lower() in result.lower()
            assert "temperature" in result.lower()
    
    def test_get_weather_empty_city(self, weather_tool):
        """Test getting weather with empty city"""
        result = weather_tool.execute(city="")
        assert "specify" in result.lower()
    
    def test_weather_format(self, weather_tool):
        """Test weather response format"""
        result = weather_tool.execute(city="Paris")
        assert "Current Conditions:" in result
        assert "Temperature:" in result
        assert "Humidity:" in result
        assert "Wind Speed:" in result


class TestCalculatorTool:
    """Test CalculatorTool"""
    
    @pytest.fixture
    def calculator_tool(self):
        """Create CalculatorTool instance"""
        return CalculatorTool()
    
    def test_tool_initialization(self, calculator_tool):
        """Test tool initializes correctly"""
        assert calculator_tool.name == "calculator"
        assert calculator_tool.description is not None
    
    def test_addition(self, calculator_tool):
        """Test addition"""
        result = calculator_tool.execute(expression="25 + 75")
        assert "100" in result
    
    def test_subtraction(self, calculator_tool):
        """Test subtraction"""
        result = calculator_tool.execute(expression="100 - 50")
        assert "50" in result
    
    def test_multiplication(self, calculator_tool):
        """Test multiplication"""
        result = calculator_tool.execute(expression="6 * 7")
        assert "42" in result
    
    def test_division(self, calculator_tool):
        """Test division"""
        result = calculator_tool.execute(expression="100 / 4")
        assert "25" in result
    
    def test_complex_expression(self, calculator_tool):
        """Test complex expression"""
        result = calculator_tool.execute(expression="(10 + 5) * 2")
        assert "30" in result
    
    def test_division_by_zero(self, calculator_tool):
        """Test division by zero"""
        result = calculator_tool.execute(expression="10 / 0")
        assert "error" in result.lower()
        assert "zero" in result.lower()
    
    def test_invalid_expression(self, calculator_tool):
        """Test invalid expression"""
        result = calculator_tool.execute(expression="invalid")
        assert "error" in result.lower() or "invalid" in result.lower()
    
    def test_empty_expression(self, calculator_tool):
        """Test empty expression"""
        result = calculator_tool.execute(expression="")
        assert "provide" in result.lower()
    
    def test_decimal_numbers(self, calculator_tool):
        """Test decimal numbers"""
        result = calculator_tool.execute(expression="3.14 * 2")
        assert "6.28" in result
    
    def test_security_validation(self, calculator_tool):
        """Test that dangerous code is rejected"""
        dangerous_expressions = [
            "__import__('os').system('ls')",
            "exec('print(1)')",
            "eval('1+1')"
        ]
        for expr in dangerous_expressions:
            result = calculator_tool.execute(expression=expr)
            assert "error" in result.lower() or "invalid" in result.lower()


class TestSearchTool:
    """Test SearchTool (placeholder)"""
    
    @pytest.fixture
    def search_tool(self):
        """Create SearchTool instance"""
        return SearchTool()
    
    def test_tool_initialization(self, search_tool):
        """Test tool initializes correctly"""
        assert search_tool.name == "search"
        assert search_tool.description is not None
    
    def test_search_placeholder(self, search_tool):
        """Test search returns placeholder response"""
        result = search_tool.execute(query="Azure AI")
        assert "placeholder" in result.lower()
        assert "azure ai" in result.lower()


class TestToolRegistry:
    """Test tool registry functionality"""
    
    def test_get_available_tools(self):
        """Test getting available tools"""
        tools = get_available_tools()
        assert isinstance(tools, dict)
        assert len(tools) > 0
        assert 'weather' in tools
        assert 'calculator' in tools
    
    def test_tool_instances(self):
        """Test that returned tools are proper instances"""
        tools = get_available_tools()
        assert isinstance(tools['weather'], WeatherTool)
        assert isinstance(tools['calculator'], CalculatorTool)
        assert isinstance(tools['search'], SearchTool)


@pytest.mark.parametrize("city,expected", [
    ("Seattle", "seattle"),
    ("New York", "new york"),
    ("Tokyo", "tokyo"),
])
class TestWeatherParameterized:
    """Parametrized tests for weather tool"""
    
    def test_weather_cities(self, city, expected):
        """Test weather for various cities"""
        tool = WeatherTool()
        result = tool.execute(city=city)
        assert expected in result.lower()


@pytest.mark.parametrize("expression,expected", [
    ("1 + 1", "2"),
    ("10 - 5", "5"),
    ("6 * 7", "42"),
    ("100 / 4", "25"),
])
class TestCalculatorParameterized:
    """Parametrized tests for calculator tool"""
    
    def test_calculations(self, expression, expected):
        """Test various calculations"""
        tool = CalculatorTool()
        result = tool.execute(expression=expression)
        assert expected in result
