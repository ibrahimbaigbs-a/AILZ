"""
Tool definitions for Hello World Agent

This module contains demo tools (weather and calculator)
that demonstrate function calling capabilities.
"""

import logging
from typing import Dict, Any
from datetime import datetime
import random

logger = logging.getLogger(__name__)


class BaseTool:
    """Base class for agent tools"""
    
    def __init__(self, name: str, description: str):
        self.name = name
        self.description = description
    
    def execute(self, **kwargs) -> str:
        """Execute the tool (to be implemented by subclasses)"""
        raise NotImplementedError


class WeatherTool(BaseTool):
    """Demo weather tool - returns mock weather data"""
    
    def __init__(self):
        super().__init__(
            name="weather",
            description="Get current weather information for a city (demo)"
        )
        
        # Mock weather conditions
        self.conditions = ['Sunny', 'Partly Cloudy', 'Cloudy', 'Rainy', 'Snowy']
        self.temp_ranges = {
            'Sunny': (65, 85),
            'Partly Cloudy': (55, 75),
            'Cloudy': (50, 70),
            'Rainy': (45, 65),
            'Snowy': (20, 35)
        }
    
    def execute(self, city: str, **kwargs) -> str:
        """
        Get weather for a city
        
        Args:
            city: City name
            
        Returns:
            Weather information as string
        """
        if not city:
            return "Please specify a city name. Example: weather Seattle"
        
        logger.info(f"Weather tool called for city: {city}")
        
        # Generate mock weather data
        condition = random.choice(self.conditions)
        temp_range = self.temp_ranges[condition]
        temperature = random.randint(temp_range[0], temp_range[1])
        humidity = random.randint(40, 80)
        wind_speed = random.randint(5, 25)
        
        # Format response
        response = f"""🌤️ Weather in {city.title()}

Current Conditions: {condition}
Temperature: {temperature}°F
Humidity: {humidity}%
Wind Speed: {wind_speed} mph
Last Updated: {datetime.now().strftime('%I:%M %p')}

Note: This is demo data for testing purposes.
"""
        return response


class CalculatorTool(BaseTool):
    """Calculator tool - performs basic math operations"""
    
    def __init__(self):
        super().__init__(
            name="calculator",
            description="Calculate mathematical expressions"
        )
        
        # Allowed operators for security
        self.allowed_operators = {'+', '-', '*', '/', '(', ')', ' ', '.'}
    
    def execute(self, expression: str, **kwargs) -> str:
        """
        Calculate math expression
        
        Args:
            expression: Mathematical expression to calculate
            
        Returns:
            Calculation result as string
        """
        if not expression:
            return "Please provide an expression. Example: calc 25 * 4"
        
        logger.info(f"Calculator tool called with expression: {expression}")
        
        try:
            # Validate expression contains only allowed characters
            if not all(c.isdigit() or c in self.allowed_operators for c in expression):
                return "Invalid expression. Only numbers and operators (+, -, *, /) are allowed."
            
            # Evaluate expression (safe because we validated characters)
            result = eval(expression)
            
            # Format response
            response = f"""🔢 Calculator Result

Expression: {expression}
Result: {result}

Supported operators: + - * / ( )
"""
            return response
            
        except ZeroDivisionError:
            return "❌ Error: Division by zero"
        except Exception as e:
            logger.error(f"Calculator error: {e}")
            return f"❌ Error: Invalid expression - {str(e)}"


class SearchTool(BaseTool):
    """Example web search tool (placeholder for extension)"""
    
    def __init__(self):
        super().__init__(
            name="search",
            description="Search the web for information (placeholder)"
        )
    
    def execute(self, query: str, **kwargs) -> str:
        """
        Search the web (placeholder implementation)
        
        Args:
            query: Search query
            
        Returns:
            Search results (placeholder)
        """
        logger.info(f"Search tool called with query: {query}")
        
        return f"""🔍 Web Search (Demo)

Query: {query}

This is a placeholder tool for demonstration purposes.
In a real implementation, this would:
1. Call a search API (e.g., Bing Search)
2. Retrieve and parse results
3. Return formatted information

To implement this tool:
- Add Bing Search API credentials to .env
- Install bing-search-api package
- Implement actual search logic
"""


def get_available_tools() -> Dict[str, BaseTool]:
    """Get all available tools"""
    return {
        'weather': WeatherTool(),
        'calculator': CalculatorTool(),
        'search': SearchTool()
    }


def get_tool_descriptions() -> str:
    """Get descriptions of all tools"""
    tools = get_available_tools()
    descriptions = []
    
    for name, tool in tools.items():
        descriptions.append(f"- {name}: {tool.description}")
    
    return "\n".join(descriptions)
