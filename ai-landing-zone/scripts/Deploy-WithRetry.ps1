#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Deploys Azure resources with retry logic for transient Azure backend failures.

.DESCRIPTION
    This script wraps Azure deployment commands with intelligent retry logic to handle
    transient Azure backend failures such as ResourceProviderExtensionError. It includes:
    - Configurable retry count and exponential backoff
    - Resource verification after "failed" deployments (handles false negatives)
    - Jitter to prevent thundering herd problems
    - Detailed logging and progress reporting

.PARAMETER Phase
    The deployment phase to run (1, 2, 3, or 'all'). Default is '2'.

.PARAMETER ResourceGroupName
    The target resource group name.

.PARAMETER ParameterFile
    Path to the .bicepparam file.

.PARAMETER MaxRetries
    Maximum number of retry attempts. Default is 3.

.PARAMETER BaseDelaySeconds
    Base delay between retries in seconds. Default is 30.

.PARAMETER VerifyAfterFailure
    If true, verify resources even after deployment failure to detect false negatives. Default is true.

.PARAMETER Location
    Azure region for the deployment. Default is 'eastus2'.

.EXAMPLE
    .\Deploy-WithRetry.ps1 -Phase 2 -ResourceGroupName "rg-ai-lz-dev" -ParameterFile "../infra/config/dev-full-phased.bicepparam"

.EXAMPLE
    .\Deploy-WithRetry.ps1 -Phase 2 -ResourceGroupName "rg-ai-lz-prod" -MaxRetries 5 -VerifyAfterFailure $true
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateSet('1', '2', '3', 'all')]
    [string]$Phase = '2',

    [Parameter(Mandatory)]
    [string]$ResourceGroupName,

    [Parameter()]
    [string]$ParameterFile = '../infra/config/dev-full-phased.bicepparam',

    [Parameter()]
    [int]$MaxRetries = 3,

    [Parameter()]
    [int]$BaseDelaySeconds = 30,

    [Parameter()]
    [bool]$VerifyAfterFailure = $true,

    [Parameter()]
    [string]$Location = 'eastus2'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Script root for relative paths
$ScriptRoot = $PSScriptRoot
$InfraRoot = Join-Path $ScriptRoot '..' 'infra'

# Known transient error patterns that warrant retry
$TransientErrorPatterns = @(
    'ResourceProviderExtensionError',
    'InternalServerError',
    'ServiceUnavailable',
    'TooManyRequests',
    'RequestTimeout',
    'OperationTimedOut',
    'DeploymentFailed'  # Added: sometimes masks transient backend issues
)

function Write-LogMessage {
    param(
        [Parameter(Mandatory)]
        [string]$Message,
        [ValidateSet('Info', 'Warning', 'Error', 'Success')]
        [string]$Level = 'Info'
    )
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $color = switch ($Level) {
        'Info'    { 'Cyan' }
        'Warning' { 'Yellow' }
        'Error'   { 'Red' }
        'Success' { 'Green' }
    }
    
    Write-Host "[$timestamp] " -NoNewline -ForegroundColor Gray
    Write-Host "[$Level] " -NoNewline -ForegroundColor $color
    Write-Host $Message
}

function Get-RetryDelayWithJitter {
    param(
        [int]$Attempt,
        [int]$BaseDelaySeconds
    )
    
    # Exponential backoff: delay = base * 2^(attempt-1)
    $exponentialDelay = $BaseDelaySeconds * [Math]::Pow(2, $Attempt - 1)
    
    # Add jitter: random value between 0.5x and 1.5x the delay
    $jitterFactor = Get-Random -Minimum 0.5 -Maximum 1.5
    $delayWithJitter = [int]($exponentialDelay * $jitterFactor)
    
    # Cap at 10 minutes
    return [Math]::Min($delayWithJitter, 600)
}

function Test-IsTransientError {
    param(
        [string]$ErrorMessage
    )
    
    foreach ($pattern in $TransientErrorPatterns) {
        if ($ErrorMessage -match $pattern) {
            return $true
        }
    }
    return $false
}

function Invoke-Phase2Verification {
    param(
        [string]$ResourceGroupName
    )
    
    Write-LogMessage "Running Phase 2 resource verification..." -Level Info
    
    $verifyScript = Join-Path $ScriptRoot 'Verify-Phase2Resources.ps1'
    if (Test-Path $verifyScript) {
        try {
            $result = & $verifyScript -ResourceGroupName $ResourceGroupName
            return $result
        }
        catch {
            Write-LogMessage "Verification script failed: $_" -Level Warning
            return $null
        }
    }
    else {
        Write-LogMessage "Verification script not found at: $verifyScript" -Level Warning
        return $null
    }
}

function Get-BicepTemplatePath {
    param(
        [string]$Phase
    )
    
    switch ($Phase) {
        '1' { return Join-Path $InfraRoot 'phase-1-minimal.bicep' }
        '2' { return Join-Path $InfraRoot 'phase-2-minimal.bicep' }
        '3' { return Join-Path $InfraRoot 'phase-3-minimal.bicep' }
        default { throw "Invalid phase: $Phase" }
    }
}

function Invoke-DeploymentWithRetry {
    param(
        [string]$Phase,
        [string]$ResourceGroupName,
        [string]$ParameterFile,
        [string]$Location,
        [int]$MaxRetries,
        [int]$BaseDelaySeconds,
        [bool]$VerifyAfterFailure
    )
    
    $templatePath = Get-BicepTemplatePath -Phase $Phase
    
    if (-not (Test-Path $templatePath)) {
        throw "Template not found: $templatePath"
    }
    
    $resolvedParamFile = if ([System.IO.Path]::IsPathRooted($ParameterFile)) {
        $ParameterFile
    }
    else {
        Join-Path $ScriptRoot $ParameterFile
    }
    
    if (-not (Test-Path $resolvedParamFile)) {
        throw "Parameter file not found: $resolvedParamFile"
    }
    
    Write-LogMessage "Starting Phase $Phase deployment with retry logic" -Level Info
    Write-LogMessage "  Template: $templatePath" -Level Info
    Write-LogMessage "  Parameters: $resolvedParamFile" -Level Info
    Write-LogMessage "  Resource Group: $ResourceGroupName" -Level Info
    Write-LogMessage "  Max Retries: $MaxRetries" -Level Info
    
    $deploymentName = "ailz-phase$Phase-$(Get-Date -Format 'yyyyMMddHHmmss')"
    $attempt = 0
    $success = $false
    $lastError = $null
    
    while ($attempt -lt $MaxRetries -and -not $success) {
        $attempt++
        Write-LogMessage "Deployment attempt $attempt of $MaxRetries (Name: $deploymentName-$attempt)" -Level Info
        
        try {
            $startTime = Get-Date
            
            $deployResult = az deployment group create `
                --resource-group $ResourceGroupName `
                --template-file $templatePath `
                --parameters $resolvedParamFile `
                --name "$deploymentName-$attempt" `
                --no-wait 2>&1
            
            # Poll for completion since we used --no-wait
            $status = 'Running'
            $pollInterval = 30
            
            while ($status -eq 'Running') {
                Start-Sleep -Seconds $pollInterval
                $elapsed = (Get-Date) - $startTime
                
                $deploymentInfo = az deployment group show `
                    --resource-group $ResourceGroupName `
                    --name "$deploymentName-$attempt" `
                    --query "properties.provisioningState" `
                    -o tsv 2>&1
                
                if ($LASTEXITCODE -eq 0) {
                    $status = $deploymentInfo
                    Write-LogMessage "Deployment status: $status (elapsed: $($elapsed.ToString('hh\:mm\:ss')))" -Level Info
                }
            }
            
            if ($status -eq 'Succeeded') {
                $success = $true
                $duration = (Get-Date) - $startTime
                Write-LogMessage "Phase $Phase deployment succeeded in $($duration.ToString('hh\:mm\:ss'))" -Level Success
            }
            else {
                # Deployment reported failure
                $errorDetails = az deployment group show `
                    --resource-group $ResourceGroupName `
                    --name "$deploymentName-$attempt" `
                    --query "properties.error" `
                    -o json 2>&1
                
                $lastError = "Deployment status: $status. Error: $errorDetails"
                Write-LogMessage "Deployment reported failure: $status" -Level Warning
                
                # Check if this is a transient error
                $isTransient = Test-IsTransientError -ErrorMessage $lastError
                
                if ($VerifyAfterFailure -and $Phase -eq '2') {
                    Write-LogMessage "Verifying resources despite deployment failure (checking for false negative)..." -Level Info
                    $verifyResult = Invoke-Phase2Verification -ResourceGroupName $ResourceGroupName
                    
                    if ($verifyResult -and $verifyResult.AllPassed) {
                        Write-LogMessage "VERIFICATION PASSED: All Phase 2 resources exist despite deployment 'failure'" -Level Success
                        Write-LogMessage "This is a known Azure backend transient issue (ResourceProviderExtensionError false negative)" -Level Info
                        $success = $true
                        break
                    }
                }
                
                if ($isTransient -and $attempt -lt $MaxRetries) {
                    $delay = Get-RetryDelayWithJitter -Attempt $attempt -BaseDelaySeconds $BaseDelaySeconds
                    Write-LogMessage "Transient error detected. Retrying in $delay seconds..." -Level Warning
                    Start-Sleep -Seconds $delay
                }
                elseif (-not $isTransient) {
                    Write-LogMessage "Non-transient error detected. Not retrying." -Level Error
                    break
                }
            }
        }
        catch {
            $lastError = $_.Exception.Message
            Write-LogMessage "Deployment attempt $attempt failed: $lastError" -Level Error
            
            $isTransient = Test-IsTransientError -ErrorMessage $lastError
            
            if ($isTransient -and $attempt -lt $MaxRetries) {
                $delay = Get-RetryDelayWithJitter -Attempt $attempt -BaseDelaySeconds $BaseDelaySeconds
                Write-LogMessage "Transient error detected. Retrying in $delay seconds..." -Level Warning
                Start-Sleep -Seconds $delay
            }
            elseif (-not $isTransient) {
                Write-LogMessage "Non-transient error detected. Not retrying." -Level Error
                break
            }
        }
    }
    
    if ($success) {
        return @{
            Success = $true
            DeploymentName = "$deploymentName-$attempt"
            Attempts = $attempt
            Message = "Deployment completed successfully"
        }
    }
    else {
        return @{
            Success = $false
            DeploymentName = "$deploymentName-$attempt"
            Attempts = $attempt
            Message = "Deployment failed after $attempt attempts. Last error: $lastError"
        }
    }
}

# Main execution
try {
    Write-LogMessage "=" * 60 -Level Info
    Write-LogMessage "Azure Landing Zone Deployment with Retry Logic" -Level Info
    Write-LogMessage "=" * 60 -Level Info
    
    if ($Phase -eq 'all') {
        foreach ($p in @('1', '2', '3')) {
            $result = Invoke-DeploymentWithRetry `
                -Phase $p `
                -ResourceGroupName $ResourceGroupName `
                -ParameterFile $ParameterFile `
                -Location $Location `
                -MaxRetries $MaxRetries `
                -BaseDelaySeconds $BaseDelaySeconds `
                -VerifyAfterFailure $VerifyAfterFailure
            
            if (-not $result.Success) {
                Write-LogMessage "Phase $p failed. Stopping deployment." -Level Error
                exit 1
            }
        }
    }
    else {
        $result = Invoke-DeploymentWithRetry `
            -Phase $Phase `
            -ResourceGroupName $ResourceGroupName `
            -ParameterFile $ParameterFile `
            -Location $Location `
            -MaxRetries $MaxRetries `
            -BaseDelaySeconds $BaseDelaySeconds `
            -VerifyAfterFailure $VerifyAfterFailure
        
        if (-not $result.Success) {
            Write-LogMessage $result.Message -Level Error
            exit 1
        }
    }
    
    Write-LogMessage "Deployment completed successfully!" -Level Success
    exit 0
}
catch {
    Write-LogMessage "Unexpected error: $_" -Level Error
    exit 1
}
