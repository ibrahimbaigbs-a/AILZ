using System.Data;
using System.Text.RegularExpressions;

namespace HelloWorldAgent.Tools;

/// <summary>
/// Calculator tool that evaluates mathematical expressions.
/// This is a DEMO tool with SECURITY RESTRICTIONS for safe evaluation.
/// Only allows basic arithmetic operations (+, -, *, /, parentheses).
/// </summary>
public class CalculatorTool : IAgentTool
{
    public string Name => "calculator";

    public string Description => "Calculate mathematical expressions (supports +, -, *, /, parentheses)";

    public Task<string> ExecuteAsync(params object[] parameters)
    {
        if (parameters == null || parameters.Length == 0)
        {
            return Task.FromResult("❌ Error: Please provide a mathematical expression. Example: 'calc 15 * 23'");
        }

        var expression = parameters[0]?.ToString()?.Trim();

        if (string.IsNullOrEmpty(expression))
        {
            return Task.FromResult("❌ Error: Expression cannot be empty.");
        }

        // Security: Validate expression only contains allowed characters
        if (!IsValidExpression(expression))
        {
            return Task.FromResult(
                "❌ Error: Invalid expression. Only numbers, +, -, *, /, parentheses, and spaces are allowed.");
        }

        try
        {
            // Evaluate the expression using DataTable.Compute (safe for basic math)
            var table = new DataTable();
            var result = table.Compute(expression, null);

            return Task.FromResult($"The result is: {result}");
        }
        catch (SyntaxErrorException)
        {
            return Task.FromResult("❌ Error: Invalid mathematical syntax. Check your expression.");
        }
        catch (Exception ex)
        {
            return Task.FromResult($"❌ Error calculating expression: {ex.Message}");
        }
    }

    /// <summary>
    /// Validates that expression only contains safe mathematical characters.
    /// SECURITY: Prevents code injection attacks.
    /// </summary>
    private bool IsValidExpression(string expression)
    {
        // Allow only: digits, spaces, +, -, *, /, (, ), .
        var validPattern = @"^[\d\s\+\-\*\/\(\)\.]+$";
        return Regex.IsMatch(expression, validPattern);
    }
}
