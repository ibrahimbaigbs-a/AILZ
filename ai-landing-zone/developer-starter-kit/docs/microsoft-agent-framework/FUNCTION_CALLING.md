# Microsoft Agent Framework - Function Calling Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 20-30 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

## Overview

**What is Function Calling?**  
Function calling (also called "tool usage") is how AI agents perform actions beyond just chatting. Think of it like giving your agent a toolbox - instead of just talking about the weather, it can actually check the weather API. Instead of guessing at math, it can run calculations.

**In Simple Terms:**  
When you ask an AI agent a question it can't answer from its training data alone, it needs to:

1. Recognize it needs help (like needing to check current weather)
2. Choose the right tool (weather API, not calculator)
3. Call the tool with correct information (city name, not random text)
4. Use the result to answer your question

This is function calling - the agent deciding when and how to use tools.

**Real-World Example:**

**Without Function Calling:**

- **You:** "What's the weather in Seattle right now?"
- **Agent:** "I don't have real-time data. Based on typical Seattle weather, it's probably rainy."

**With Function Calling:**

- **You:** "What's the weather in Seattle right now?"
- **Agent:** _[Recognizes it needs current data → Calls get_weather("Seattle") → Receives "52°F, partly cloudy"]_ "It's currently 52°F and partly cloudy in Seattle."

**📚 Glossary of Terms:**

- **Function Calling** - When an AI agent executes a function/tool to get information or perform actions
- **Tool** - A capability the agent can use (weather API, calculator, database query, etc.)
- **Function Definition** - Description of what a function does and what parameters it needs
- **Parameters** - Information the function needs to work (like city name for weather function)
- **Type Hints** - Python syntax that specifies what type of data a parameter expects (string, number, etc.)
- **JSON Schema** - A format for describing function parameters in a structured way
- **Tool Choice** - Telling the agent which tool to use (auto, required, or specific tool)

---

## Table of Contents

1. [Why Use Function Calling?](#why-use-function-calling)
2. [Basic Function Calling](#basic-function-calling)
3. [Function Definition Best Practices](#function-definition-best-practices)
4. [Advanced Patterns](#advanced-patterns)
5. [Error Handling](#error-handling)
6. [Testing Functions](#testing-functions)
7. [Production Tips](#production-tips)
8. [Troubleshooting](#troubleshooting)
9. [Next Steps](#next-steps)

---

## Why Use Function Calling?

**What Agents Can Do With Functions:**

- ☀️ **Real-time Data Access** - Check weather, stock prices, news
- 🗄️ **Database Operations** - Query customer data, update records
- 📧 **External Actions** - Send emails, create tickets, schedule meetings
- 🔢 **Calculations** - Complex math, financial projections
- 🌐 **API Integration** - Call third-party services (maps, translation, etc.)
- 📁 **File Operations** - Read documents, generate reports, process images

**Benefits:**

- ✅ **Accuracy** - Get real data instead of guessing
- ✅ **Capability** - Extend agent beyond conversation
- ✅ **Automation** - Agent handles multi-step workflows
- ✅ **Integration** - Connect to your existing systems

---

## Basic Function Calling

### Python Example: Weather Tool

**Step 1: Define Your Function** 📝

```python
"""Simple weather tool for demonstration."""
from typing import Dict, Any

def get_weather(location: str, units: str = "fahrenheit") -> Dict[str, Any]:
    """
    Get current weather for a location.

    Args:
        location: City name or coordinates (e.g., "Seattle" or "47.6062,-122.3321")
        units: Temperature units - "celsius" or "fahrenheit" (default: fahrenheit)

    Returns:
        Dictionary with temperature, conditions, and location
    """
    # In production, this would call a real weather API
    # For demo, we return sample data
    return {
        "location": location,
        "temperature": 52,
        "units": units,
        "conditions": "partly cloudy",
        "humidity": 65,
        "wind_speed": 8
    }
```

> **💡 Why the docstring?** The agent reads this description to understand what the function does. Clear docstrings = better tool selection!

**Step 2: Register Function with Agent** 🔧

```python
"""Register weather tool with agent."""
from agent_framework import Agent, AgentConfig, FunctionTool
from azure.identity import DefaultAzureCredential
import os

# Create agent configuration
credential = DefaultAzureCredential()
config = AgentConfig(
    name="weather-agent",
    endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
    deployment="gpt-4o",
    credential=credential,
    instructions="You are a helpful weather assistant. Use the get_weather tool to provide current weather information."
)

# Create function tool from Python function
weather_tool = FunctionTool.from_function(get_weather)

# Create agent with the tool
agent = Agent(config=config, tools=[weather_tool])
```

> **✅ Success Check:** Agent now has access to the weather tool!

**Step 3: Use the Agent** 🚀

```python
"""Agent will automatically call the weather function when needed."""

# The agent decides when to use the tool
response = agent.run("What's the weather like in Seattle?")
print(response)
```

**What Happens Behind the Scenes:**

1. Agent receives question: "What's the weather like in Seattle?"
2. Agent recognizes it needs current weather data
3. Agent calls: `get_weather(location="Seattle", units="fahrenheit")`
4. Function returns: `{"location": "Seattle", "temperature": 52, ...}`
5. Agent uses result to answer: "It's currently 52°F and partly cloudy in Seattle."

> **💡 The Magic:** You didn't tell the agent to use the function - it figured it out automatically!

---

## Function Definition Best Practices

### 1. Clear Names and Descriptions

**❌ Bad:**

```python
def w(l, u):
    """Get weather."""
    pass
```

**✅ Good:**

```python
def get_weather(location: str, units: str = "fahrenheit"):
    """
    Get current weather conditions for a specified location.

    Use this function when users ask about weather, temperature,
    or atmospheric conditions for a specific place.

    Args:
        location: City name (e.g., "Seattle"), state with city (e.g., "Seattle, WA"),
                 or coordinates (e.g., "47.6062,-122.3321")
        units: Temperature measurement - "celsius" or "fahrenheit"

    Returns:
        Current weather data including temperature, conditions, humidity, and wind
    """
    pass
```

> **💡 Why?** The agent uses your description to decide when to call the function. More detail = better decisions!

### 2. Use Type Hints

**❌ Bad:**

```python
def calculate_total(items, tax_rate):
    pass
```

**✅ Good:**

```python
from typing import List, Dict

def calculate_total(items: List[Dict[str, float]], tax_rate: float) -> float:
    """
    Calculate total price including tax.

    Args:
        items: List of items, each with 'price' and 'quantity' keys
        tax_rate: Tax rate as decimal (e.g., 0.08 for 8% tax)

    Returns:
        Total price including tax
    """
    pass
```

> **💡 Why?** Type hints help the agent pass the right data type (prevents errors).

### 3. Provide Defaults for Optional Parameters

**✅ Good:**

```python
def search_database(
    query: str,
    limit: int = 10,
    offset: int = 0,
    sort_by: str = "relevance"
) -> List[Dict[str, Any]]:
    """
    Search database with optional pagination and sorting.

    Args:
        query: Search query string (required)
        limit: Maximum number of results (default: 10)
        offset: Number of results to skip for pagination (default: 0)
        sort_by: Sort field - "relevance", "date", or "name" (default: relevance)

    Returns:
        List of matching records
    """
    pass
```

> **💡 Why?** Agent can call the function with just the query if other parameters aren't relevant.

### 4. Return Structured Data

**❌ Bad:**

```python
def get_user_info(user_id: str) -> str:
    return f"John Doe, john@example.com, Premium Plan"
```

**✅ Good:**

```python
def get_user_info(user_id: str) -> Dict[str, Any]:
    """Get user account information."""
    return {
        "name": "John Doe",
        "email": "john@example.com",
        "plan": "Premium",
        "account_created": "2023-01-15",
        "active": True
    }
```

> **💡 Why?** Structured data (dictionaries) are easier for the agent to parse and use in follow-up responses.

---

## Advanced Patterns

### Pattern 1: Multiple Related Functions

Give the agent a full toolkit for a domain:

```python
"""E-commerce agent with multiple tools."""

def search_products(query: str, category: str = None, max_price: float = None) -> List[Dict]:
    """Search product catalog with optional filters."""
    pass

def get_product_details(product_id: str) -> Dict:
    """Get detailed information about a specific product."""
    pass

def check_inventory(product_id: str, location: str = "warehouse") -> Dict:
    """Check product availability and stock levels."""
    pass

def calculate_shipping(product_id: str, zip_code: str) -> Dict:
    """Calculate shipping cost and estimated delivery date."""
    pass

# Register all tools with agent
from agent_framework import FunctionTool

tools = [
    FunctionTool.from_function(search_products),
    FunctionTool.from_function(get_product_details),
    FunctionTool.from_function(check_inventory),
    FunctionTool.from_function(calculate_shipping)
]

agent = Agent(config=config, tools=tools)
```

**Agent Can Now:**

- Search for products
- Get detailed specs
- Check if items are in stock
- Calculate shipping costs

All automatically based on user questions!

### Pattern 2: Tool Choice Control

Sometimes you want to force the agent to use a specific tool:

```python
"""Control when agent uses tools."""
from agent_framework import ToolChoice

# Let agent decide (default)
response = agent.run("What's the weather?", tool_choice=ToolChoice.AUTO)

# Force agent to use a tool (any available tool)
response = agent.run("What's the weather?", tool_choice=ToolChoice.REQUIRED)

# Force agent to use specific tool
response = agent.run(
    "What's the weather?",
    tool_choice=ToolChoice.FUNCTION,
    tool_name="get_weather"
)

# Prevent agent from using any tools
response = agent.run("What's the weather?", tool_choice=ToolChoice.NONE)
```

**When to Use:**

- `AUTO` - Normal use (agent decides)
- `REQUIRED` - You know the answer needs a tool call
- `FUNCTION` - You want a specific action performed
- `NONE` - You want conversational response only

### Pattern 3: Sequential Function Calls

Agent can chain multiple function calls:

```python
"""Agent chains functions automatically."""

def get_user_location(user_id: str) -> Dict:
    """Get user's location from profile."""
    return {"city": "Seattle", "state": "WA", "zip": "98101"}

def get_weather(location: str) -> Dict:
    """Get weather for location."""
    return {"temperature": 52, "conditions": "partly cloudy"}

def get_recommendations(weather: str, temperature: int) -> List[str]:
    """Suggest activities based on weather."""
    if temperature > 60:
        return ["Visit Pike Place Market", "Walk along the waterfront"]
    else:
        return ["Visit museums", "Try indoor rock climbing"]

# Register all functions
tools = [
    FunctionTool.from_function(get_user_location),
    FunctionTool.from_function(get_weather),
    FunctionTool.from_function(get_recommendations)
]

agent = Agent(config=config, tools=tools)

# Agent will call all three functions automatically!
response = agent.run("What should user123 do today?")
```

**Agent's Thought Process:**

1. "I need the user's location" → Calls `get_user_location("user123")`
2. "Now I need the weather there" → Calls `get_weather("Seattle")`
3. "Now I can suggest activities" → Calls `get_recommendations("partly cloudy", 52)`
4. Returns: "Based on the 52°F partly cloudy weather in Seattle, I recommend visiting museums or trying indoor rock climbing."

---

## Error Handling

### Handle Errors Gracefully

**✅ Good Function with Error Handling:**

```python
"""Function with proper error handling."""
import requests
from typing import Dict, Optional

def get_weather(location: str, units: str = "fahrenheit") -> Dict[str, Any]:
    """
    Get current weather with error handling.

    Args:
        location: City name or coordinates
        units: Temperature units (celsius or fahrenheit)

    Returns:
        Weather data or error information
    """
    try:
        # Validate inputs
        if not location or not location.strip():
            return {
                "error": True,
                "message": "Location cannot be empty"
            }

        if units not in ["celsius", "fahrenheit"]:
            return {
                "error": True,
                "message": f"Invalid units '{units}'. Use 'celsius' or 'fahrenheit'."
            }

        # Call weather API
        api_key = os.getenv("OPENWEATHER_API_KEY")
        if not api_key:
            return {
                "error": True,
                "message": "Weather API key not configured"
            }

        url = "https://api.openweathermap.org/data/2.5/weather"
        params = {
            "q": location,
            "appid": api_key,
            "units": "imperial" if units == "fahrenheit" else "metric"
        }

        response = requests.get(url, params=params, timeout=10)
        response.raise_for_status()

        data = response.json()

        return {
            "error": False,
            "location": data["name"],
            "temperature": data["main"]["temp"],
            "units": units,
            "conditions": data["weather"][0]["description"],
            "humidity": data["main"]["humidity"]
        }

    except requests.exceptions.Timeout:
        return {
            "error": True,
            "message": "Weather service is taking too long to respond. Please try again."
        }

    except requests.exceptions.HTTPError as e:
        if e.response.status_code == 404:
            return {
                "error": True,
                "message": f"Location '{location}' not found. Please check the spelling."
            }
        return {
            "error": True,
            "message": f"Weather service error: {str(e)}"
        }

    except Exception as e:
        return {
            "error": True,
            "message": f"Unexpected error: {str(e)}"
        }
```

> **💡 Why return errors instead of raising?** The agent can read error messages and explain them to users in a friendly way!

---

## Testing Functions

### Test Before Registering

**Always test functions independently:**

```python
"""Test functions before giving them to agents."""

def test_get_weather():
    """Test weather function."""
    # Test valid input
    result = get_weather("Seattle")
    assert result["error"] == False
    assert "temperature" in result
    print("✅ Valid input test passed")

    # Test empty location
    result = get_weather("")
    assert result["error"] == True
    assert "empty" in result["message"].lower()
    print("✅ Empty location test passed")

    # Test invalid units
    result = get_weather("Seattle", "kelvin")
    assert result["error"] == True
    assert "invalid" in result["message"].lower()
    print("✅ Invalid units test passed")

    print("✅ All tests passed!")

# Run tests
test_get_weather()
```

### Test Agent Function Calling

**Test the full agent workflow:**

```python
"""Test agent's function calling behavior."""

def test_agent_weather():
    """Test agent uses weather function correctly."""
    agent = Agent(config=config, tools=[weather_tool])

    # Test 1: Agent should call function
    response = agent.run("What's the weather in Seattle?")
    assert "52" in response or "temperature" in response.lower()
    print("✅ Agent called weather function")

    # Test 2: Agent should handle errors
    response = agent.run("What's the weather in XYZ123?")
    assert "not found" in response.lower() or "error" in response.lower()
    print("✅ Agent handled invalid location")

    # Test 3: Agent shouldn't call function when not needed
    response = agent.run("What is weather?")
    # Check if function was called (should not be for definition question)
    print("✅ Agent doesn't over-use functions")

test_agent_weather()
```

---

## Production Tips

### 1. Rate Limiting

Prevent excessive API calls:

```python
"""Rate limit function calls."""
from functools import wraps
from time import time, sleep

# Simple rate limiter
call_times = {}

def rate_limit(max_calls: int, period: int):
    """
    Decorator to limit function calls.

    Args:
        max_calls: Maximum calls allowed
        period: Time period in seconds
    """
    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            now = time()
            func_name = func.__name__

            if func_name not in call_times:
                call_times[func_name] = []

            # Remove old calls outside the period
            call_times[func_name] = [
                t for t in call_times[func_name]
                if now - t < period
            ]

            # Check if we've exceeded the limit
            if len(call_times[func_name]) >= max_calls:
                wait_time = period - (now - call_times[func_name][0])
                return {
                    "error": True,
                    "message": f"Rate limit exceeded. Try again in {wait_time:.1f} seconds."
                }

            # Record this call
            call_times[func_name].append(now)

            # Execute function
            return func(*args, **kwargs)

        return wrapper
    return decorator

# Use it
@rate_limit(max_calls=10, period=60)  # 10 calls per minute
def get_weather(location: str) -> Dict:
    """Rate-limited weather function."""
    pass
```

### 2. Caching Results

Avoid redundant API calls:

```python
"""Cache function results."""
from functools import lru_cache
from datetime import datetime, timedelta

# Simple time-based cache
cache = {}
CACHE_DURATION = timedelta(minutes=10)

def cached_weather(location: str) -> Dict:
    """Weather function with caching."""
    now = datetime.now()
    cache_key = location.lower()

    # Check cache
    if cache_key in cache:
        cached_time, cached_data = cache[cache_key]
        if now - cached_time < CACHE_DURATION:
            return {**cached_data, "from_cache": True}

    # Fetch fresh data
    result = get_weather(location)

    # Store in cache
    if not result.get("error"):
        cache[cache_key] = (now, result)

    return result
```

### 3. Logging Function Calls

Track what the agent is doing:

```python
"""Log function calls for debugging."""
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

def logged_function(func):
    """Decorator to log function calls."""
    @wraps(func)
    def wrapper(*args, **kwargs):
        logger.info(f"Calling {func.__name__} with args={args}, kwargs={kwargs}")

        try:
            result = func(*args, **kwargs)
            logger.info(f"{func.__name__} returned: {result}")
            return result
        except Exception as e:
            logger.error(f"{func.__name__} failed: {str(e)}")
            raise

    return wrapper

@logged_function
def get_weather(location: str) -> Dict:
    """Logged weather function."""
    pass
```

---

## Troubleshooting

### Agent Not Calling Function

**Problem:** Agent responds without using the function.

**Solutions:**

1. **Check function description:**

   ```python
   # ❌ Vague description
   def get_weather(location):
       """Get weather."""

   # ✅ Clear description
   def get_weather(location: str) -> Dict:
       """Get current weather conditions for a location. Use this when users ask about weather, temperature, or climate."""
   ```

2. **Update agent instructions:**

   ```python
   config = AgentConfig(
       instructions="You are a weather assistant. Always use the get_weather function to provide current weather information. Never guess or use outdated information."
   )
   ```

3. **Force tool usage:**
   ```python
   response = agent.run("What's the weather?", tool_choice=ToolChoice.REQUIRED)
   ```

### Function Returns Error

**Problem:** Function is called but returns errors.

**Check:**

1. **Environment variables set?**

   ```python
   print(os.getenv("OPENWEATHER_API_KEY"))  # Should not be None
   ```

2. **Parameters correct type?**

   ```python
   # Agent might pass wrong type
   def get_weather(location: str) -> Dict:
       # Validate input type
       if not isinstance(location, str):
           return {"error": True, "message": f"Location must be string, got {type(location)}"}
   ```

3. **API accessible?**
   ```python
   # Test API directly
   import requests
   response = requests.get("https://api.openweathermap.org/data/2.5/weather?q=Seattle&appid=YOUR_KEY")
   print(response.status_code)
   ```

### Agent Calls Wrong Function

**Problem:** Agent calls function A when it should call function B.

**Solutions:**

1. **Make descriptions more specific:**

   ```python
   def search_products(query: str):
       """Search the product catalog. Use this ONLY when users want to find or browse products."""

   def get_product_details(product_id: str):
       """Get details about a specific product. Use this ONLY when users ask about a specific product they already know."""
   ```

2. **Add examples to docstrings:**
   ```python
   def get_weather(location: str):
       """
       Get current weather conditions.

       Use this when users ask:
       - "What's the weather in Seattle?"
       - "Is it raining in Tokyo?"
       - "What's the temperature in Paris?"
       """
   ```

---

## Next Steps

Now that you understand function calling, explore:

- **[Multi-Modal Agents](MULTI_MODAL.md)** - Agents that process images and text
- **[Agent Evaluation](EVALUATION.md)** - Test your agent's function calling accuracy
- **[Orchestration](ORCHESTRATION.md)** - Coordinate multiple agents with different tools
- **[Production Deployment](../deployment/production-guide.md)** - Deploy agents with functions to Azure

---

## Resources

- [Microsoft Agent Framework Documentation](https://learn.microsoft.com/en-us/azure/ai-services/agents/)
- [Azure OpenAI Function Calling](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/function-calling)
- [OpenAPI Schema for Functions](https://swagger.io/specification/)
- [Python Type Hints Guide](https://docs.python.org/3/library/typing.html)
