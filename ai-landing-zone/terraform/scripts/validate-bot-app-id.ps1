<#
.SYNOPSIS
    Validates that a Microsoft Entra App ID exists in the current tenant.

.DESCRIPTION
    This script checks whether a given App ID (Client ID) exists as a service principal
    in the current Microsoft Entra ID tenant. It is designed to be called by Terraform's
    external data source during plan/apply operations to validate Bot Service App IDs
    before deployment.

    The script uses Azure CLI to query service principals, which is more reliable and
    widely available than the msgraph Terraform provider (which has limitations in
    production scenarios).

.PARAMETER AppId
    The Microsoft Entra application (client) ID to validate.
    Must be a valid GUID format.

.OUTPUTS
    JSON object with validation results:
    {
        "exists": "true" or "false",
        "app_id": "<provided-app-id>",
        "error": "<error-message-if-any>"
    }

.EXAMPLE
    .\validate-bot-app-id.ps1 -AppId "12345678-1234-1234-1234-123456789012"

.NOTES
    Requirements:
    - Azure CLI must be installed and available in PATH
    - User must be authenticated to Azure (az login)
    - User must have permissions to read service principals (Directory.Read.All or equivalent)

    Exit Codes:
    - 0: Always (success or validation failure - results returned in JSON)
    - Script NEVER exits non-zero (Terraform external data source requirement)

    Author: AI Landing Zone Team
    Date: November 18, 2025
    Version: 1.0.0
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')]
    [string]$AppId
)

# Set strict error handling
$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

# Function to write JSON output (Terraform external data source format)
function Write-JsonOutput {
    param(
        [bool]$Exists,
        [string]$AppIdValue,
        [string]$ErrorMessage = ""
    )
    
    $output = @{
        exists = $Exists.ToString().ToLower()
        app_id = $AppIdValue
    }
    
    if ($ErrorMessage) {
        $output.error = $ErrorMessage
    }
    
    # Output JSON to stdout (captured by Terraform)
    $output | ConvertTo-Json -Compress
}

# Function to check Azure CLI availability
function Test-AzureCli {
    try {
        $null = Get-Command az -ErrorAction Stop
        return $true
    }
    catch {
        return $false
    }
}

# Function to check Azure CLI authentication
function Test-AzureCliAuthentication {
    try {
        $accountInfo = az account show 2>$null | ConvertFrom-Json
        return ($null -ne $accountInfo)
    }
    catch {
        return $false
    }
}

# Main execution
try {
    # Validate Azure CLI is available
    if (-not (Test-AzureCli)) {
        Write-JsonOutput -Exists $false -AppIdValue $AppId -ErrorMessage "Azure CLI (az) is not installed or not in PATH. Install from: https://aka.ms/InstallAzureCLI"
        exit 0  # Always exit 0 for Terraform external data source - error in JSON
    }
    
    # Validate Azure CLI authentication
    if (-not (Test-AzureCliAuthentication)) {
        Write-JsonOutput -Exists $false -AppIdValue $AppId -ErrorMessage "Not authenticated to Azure CLI. Run 'az login' to authenticate."
        exit 0  # Always exit 0 for Terraform external data source - error in JSON
    }
    
    # Query for service principal by App ID
    # Use --query to filter by appId and return only the id field
    $spQuery = "az ad sp list --filter `"appId eq '$AppId'`" --query '[].id' --output json 2>&1"
    $spResult = Invoke-Expression $spQuery
    
    # Check if command succeeded
    if ($LASTEXITCODE -ne 0) {
        Write-JsonOutput -Exists $false -AppIdValue $AppId -ErrorMessage "Azure CLI query failed: $spResult"
        exit 0  # Always exit 0 for Terraform external data source - error in JSON
    }
    
    # Parse JSON result
    try {
        $servicePrincipals = $spResult | ConvertFrom-Json
        
        # Robust check for array/collection - works with all PowerShell array types
        $exists = $false
        if ($null -ne $servicePrincipals) {
            # Check if it's an array with items
            if ($servicePrincipals -is [System.Array]) {
                $exists = $servicePrincipals.Length -gt 0
            }
            # Or a single non-null object (Azure CLI returns single object, not array, if only one result)
            elseif ($servicePrincipals -is [PSCustomObject] -or $servicePrincipals -is [string]) {
                $exists = $true
            }
        }
        
        # Write success result
        Write-JsonOutput -Exists $exists -AppIdValue $AppId
        exit 0
    }
    catch {
        Write-JsonOutput -Exists $false -AppIdValue $AppId -ErrorMessage "Failed to parse Azure CLI output: $_"
        exit 0  # Always exit 0 for Terraform external data source - error in JSON
    }
}
catch {
    # Catch-all for unexpected errors
    Write-JsonOutput -Exists $false -AppIdValue $AppId -ErrorMessage "Unexpected error: $($_.Exception.Message)"
    exit 0  # Always exit 0 for Terraform external data source - error in JSON
}
