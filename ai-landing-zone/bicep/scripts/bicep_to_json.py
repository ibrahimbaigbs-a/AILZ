#!/usr/bin/env python3
"""Convert Bicep parameter objects to JSON for ARM template deployments.

Usage:
    python3 bicep_to_json.py <bicepparam_file> <output_file> <toggles_json> [target_phase]
    
Example:
    python3 bicep_to_json.py dev-full-phased.bicepparam phase-2-params.json '{"cosmosDb":true}' phase-2
    
The optional target_phase argument controls which parameters are included:
    - phase-2: Includes performanceConfiguration (AI Search, Cosmos DB, Container Apps)
    - phase-4: Excludes performanceConfiguration (not used in firewall/routing phase)
    - (default): Includes all parameters for backward compatibility
"""

import re
import json
import sys


def extract_balanced_block(content, param_name):
    """Extract a complete block for a parameter, handling nested braces.
    
    This function skips commented-out parameter blocks (where content is mostly comments)
    and finds the first "real" (uncommented) block.
    
    Args:
        content: Full file content
        param_name: Name of the parameter to extract
        
    Returns:
        The block content as a string, or None if not found
    """
    # Find all occurrences of the parameter declaration
    pattern = rf'param {param_name} = \{{'
    
    for match in re.finditer(pattern, content):
        start_idx = match.end() - 1  # Position at the opening brace
        
        # Count braces to find the matching closing brace
        brace_count = 0
        idx = start_idx
        while idx < len(content):
            char = content[idx]
            if char == '{':
                brace_count += 1
            elif char == '}':
                brace_count -= 1
                if brace_count == 0:
                    # Found the matching closing brace
                    block = content[start_idx:idx + 1]
                    
                    # Check if this block is mostly comments (commented-out example)
                    # Count non-empty, non-comment lines
                    lines = block.split('\n')
                    real_content_lines = 0
                    for line in lines:
                        stripped = line.strip()
                        # Skip empty lines and pure comment lines
                        if stripped and not stripped.startswith('//'):
                            # Check if the line has actual content after removing inline comments
                            content_part = stripped.split('//')[0].strip()
                            if content_part and content_part not in ['{', '}']:
                                real_content_lines += 1
                    
                    # If we found enough real content lines, this is the actual block
                    if real_content_lines >= 3:  # At least 3 real key-value lines
                        return block
                    # Otherwise, continue to the next match
                    break
            idx += 1
    
    return None


def extract_balanced_array(content, param_name):
    """Extract a complete array block for a parameter, handling nested brackets.

    This intentionally anchors to the beginning of a line to avoid matching commented examples
    like `// param <name> = [`.

    Args:
        content: Full file content
        param_name: Name of the parameter to extract

    Returns:
        The array content as a string (including the outer brackets), or None if not found
    """
    pattern = rf'^\s*param\s+{re.escape(param_name)}\s*=\s*\['
    match = re.search(pattern, content, re.MULTILINE)
    if not match:
        return None

    start_idx = match.end() - 1  # Position at the opening bracket

    bracket_count = 0
    idx = start_idx
    while idx < len(content):
        char = content[idx]
        if char == '[':
            bracket_count += 1
        elif char == ']':
            bracket_count -= 1
            if bracket_count == 0:
                return content[start_idx:idx + 1]
        idx += 1

    return None


def bicep_to_json(bicep_text):
    """Convert Bicep object syntax to JSON.
    
    Handles:
    - Removing 'param xxx = ' prefix
    - Converting // comments
    - Converting 'single quotes' to "double quotes"
    - Adding quotes around unquoted keys
    - Adding commas between key-value pairs (Bicep doesn't require them, JSON does)
    - Removing trailing commas
    """
    # Remove param declaration prefix
    text = re.sub(r'^param \w+ = ', '', bicep_text.strip())
    
    # Remove single-line comments (// ...)
    text = re.sub(r'//[^\n]*', '', text)
    
    # Replace single quotes with double quotes for string values
    text = re.sub(r"'([^']*)'", r'"\1"', text)
    
    # Add quotes around unquoted keys (word: -> "word":)
    text = re.sub(r'(\s*)(\w+)(\s*:\s*)', r'\1"\2"\3', text)
    
    # Add commas between lines that end with a value and are followed by another key
    # Match: end of value (string/bool/number/object/array) followed by newline and key
    # Pattern: value at end of line, followed by whitespace and a quoted key
    text = re.sub(r'("|\d|true|false|\}|\])(\s*)\n(\s*")', r'\1,\2\n\3', text)
    
    # Remove trailing commas before closing braces/brackets
    text = re.sub(r',(\s*[}\]])', r'\1', text)
    
    # Parse and return as dict
    try:
        return json.loads(text)
    except json.JSONDecodeError as e:
        print(f"JSON parse error: {e}", file=sys.stderr)
        print(f"Attempted JSON:\n{text}", file=sys.stderr)
        raise


def main():
    if len(sys.argv) < 4:
        print("Usage: bicep_to_json.py <bicepparam_file> <output_file> <toggles_json> [target_phase]", file=sys.stderr)
        sys.exit(1)
    
    bicepparam_file = sys.argv[1]
    output_file = sys.argv[2]
    toggles_json = sys.argv[3]
    target_phase = sys.argv[4] if len(sys.argv) > 4 else None
    
    # Read bicepparam file
    with open(bicepparam_file, 'r') as f:
        content = f.read()
    
    # Extract namingConfiguration block (handles deeply nested objects)
    # Use brace-counting to find the complete block instead of simple regex
    naming_match = extract_balanced_block(content, 'namingConfiguration')
    
    # Extract tags block
    tags_match = extract_balanced_block(content, 'tags')
    
    # Extract securityGroupObjectIds array
    security_groups_raw = extract_balanced_array(content, 'securityGroupObjectIds') or '[]'
    
    # Extract performanceConfiguration block (AI Search, Cosmos DB, Container Apps optimization)
    # Only include for phases that use it (Phase 1, Phase 2)
    # Phase 3 (VMs/Bastion), Phase 4 (firewall/routing) and Phase 5/6 don't use performanceConfiguration
    phases_with_performance_config = {'phase-1', 'phase-2', None}  # None = include for backward compat
    include_performance = target_phase in phases_with_performance_config
    
    performance_match = extract_balanced_block(content, 'performanceConfiguration') if include_performance else None
    
    # Convert to JSON
    naming = bicep_to_json(naming_match) if naming_match else {}
    tags = bicep_to_json(tags_match) if tags_match else {}
    security_groups = bicep_to_json(security_groups_raw) if security_groups_raw else []
    toggles = json.loads(toggles_json)
    
    # Create ARM parameters JSON with phase-appropriate parameters
    params = {
        "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
        "contentVersion": "1.0.0.0",
        "parameters": {
            "deployToggles": {"value": toggles},
            "namingConfiguration": {"value": naming},
            "tags": {"value": tags},
            "securityGroupObjectIds": {"value": security_groups}
        }
    }
    
    # Only include performanceConfiguration for phases that define this parameter
    if include_performance:
        performance = bicep_to_json(performance_match) if performance_match else {}
        params["parameters"]["performanceConfiguration"] = {"value": performance}
    
    with open(output_file, 'w') as f:
        json.dump(params, f, indent=2)
    
    print(f"  ✅ Parameters JSON generated: {output_file}")


if __name__ == '__main__':
    main()
