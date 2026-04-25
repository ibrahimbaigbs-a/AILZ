param()

function Write-Result {
    param(
        [string]$PrincipalId,
        [string]$ErrorMessage,
        [int]$Attempts,
        [double]$ElapsedSeconds
    )

    $payload = [ordered]@{
        principal_id   = $PrincipalId
        error          = $ErrorMessage
        attempts       = $Attempts.ToString()
        elapsedSeconds = [math]::Round($ElapsedSeconds, 2).ToString()
    }

    Write-Output ($payload | ConvertTo-Json -Compress)
}

try {
    $rawInput = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($rawInput)) {
        Write-Result -PrincipalId "" -ErrorMessage "Missing query payload from Terraform external data source." -Attempts 0 -ElapsedSeconds 0
        exit 0
    }

    $query = $rawInput | ConvertFrom-Json
    $resourceId = $query.resource_id
    $apiVersion = if ($query.api_version) { $query.api_version } else { "2025-04-01-preview" }
    $timeoutSeconds = if ($query.timeout_seconds) { [int]$query.timeout_seconds } else { 900 }
    $pollSeconds = if ($query.poll_seconds) { [int]$query.poll_seconds } else { 30 }

    if (-not $resourceId) {
        Write-Result -PrincipalId "" -ErrorMessage "resource_id was not provided to the identity polling script." -Attempts 0 -ElapsedSeconds 0
        exit 0
    }

    $azCli = Get-Command -Name az -ErrorAction SilentlyContinue
    if (-not $azCli) {
        Write-Result -PrincipalId "" -ErrorMessage "Azure CLI (az) is required but was not found in PATH." -Attempts 0 -ElapsedSeconds 0
        exit 0
    }

    try {
        az account show --only-show-errors | Out-Null
    }
    catch {
        Write-Result -PrincipalId "" -ErrorMessage "Azure CLI is not logged in. Ensure 'az login' (or Azure Login action) ran before Terraform." -Attempts 0 -ElapsedSeconds 0
        exit 0
    }

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $attempts = 0
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    $lastError = "Identity not yet provisioned."
    $consecutiveFailures = 0
    $maxConsecutiveFailures = 5
    $fatalErrorDetected = $false

    # Suppress all console output for Terraform external data source compatibility
    # Only the final JSON result via Write-Output should go to stdout

    while ($true) {
        $attempts++
        
        # Adaptive polling interval: Start aggressive, then back off
        # First 3 minutes: poll every 10s (fast feedback if resource exists)
        # 3-10 minutes: poll every 30s (normal provisioning)
        # After 10 minutes: poll every 45s (final replication phase)
        $elapsed = $stopwatch.Elapsed.TotalSeconds
        if ($elapsed -lt 180) {
            $currentPollInterval = 10
        }
        elseif ($elapsed -lt 600) {
            $currentPollInterval = 30
        }
        else {
            $currentPollInterval = 45
        }

        try {
            # Capture both stdout and stderr for better diagnostics
            $tempErrorFile = [System.IO.Path]::GetTempFileName()
            # Construct URL with proper escaping - ensure no double slashes or malformed URLs
            # Use single quotes to prevent PowerShell variable expansion issues
            $apiUrl = "https://management.azure.com${resourceId}?api-version=${apiVersion}"
            
            # Call az rest with explicit quoting to prevent URL parsing issues
            $responseJson = & az rest --method get --url "$apiUrl" 2>$tempErrorFile
            $exitCode = $LASTEXITCODE
            $errorOutput = if (Test-Path $tempErrorFile) { Get-Content $tempErrorFile -Raw } else { "" }
            Remove-Item $tempErrorFile -Force -ErrorAction SilentlyContinue

            if ($exitCode -ne 0) {
                $consecutiveFailures++
                $lastError = "Azure REST call failed (exit code: $exitCode). Error: $errorOutput"
                
                # Detect fatal errors early (fail fast)
                if ($errorOutput -match "AuthorizationFailed|Forbidden|InvalidAuthenticationToken") {
                    $fatalErrorDetected = $true
                    $stopwatch.Stop()
                    $message = "FATAL: Authentication/Authorization error detected. This will not resolve with retries. Error: $errorOutput"
                    Write-Result -PrincipalId "" -ErrorMessage $message -Attempts $attempts -ElapsedSeconds $stopwatch.Elapsed.TotalSeconds
                    exit 0
                }
                
                # Detect if resource doesn't exist and won't be created
                if ($errorOutput -match "ResourceGroupNotFound") {
                    $fatalErrorDetected = $true
                    $stopwatch.Stop()
                    $message = "FATAL: Resource group not found. This indicates a deployment failure. Error: $errorOutput"
                    Write-Result -PrincipalId "" -ErrorMessage $message -Attempts $attempts -ElapsedSeconds $stopwatch.Elapsed.TotalSeconds
                    exit 0
                }
                
                # Classify error types for better logging
                if ($errorOutput -match "ResourceNotFound|NotFound") {
                    $lastError = "Resource not found - still provisioning (attempt $attempts)"
                }
                elseif ($errorOutput -match "throttl|TooManyRequests" -or $exitCode -eq 429) {
                    $lastError = "Azure API throttled - will retry with backoff (attempt $attempts)"
                    # Add extra delay for throttling
                    Start-Sleep -Seconds 15
                }
                else {
                    $lastError = "Unexpected error (exit $exitCode): $($errorOutput.Substring(0, [Math]::Min(200, $errorOutput.Length)))"
                }
                
                # Fail early if too many consecutive failures (indicates systemic issue)
                if ($consecutiveFailures -ge $maxConsecutiveFailures -and $elapsed -lt 120) {
                    $fatalErrorDetected = $true
                    $stopwatch.Stop()
                    $message = "FATAL: $maxConsecutiveFailures consecutive failures within 2 minutes. This suggests a deployment or configuration issue. Last error: $lastError"
                    Write-Result -PrincipalId "" -ErrorMessage $message -Attempts $attempts -ElapsedSeconds $stopwatch.Elapsed.TotalSeconds
                    exit 0
                }
            }
            elseif ([string]::IsNullOrWhiteSpace($responseJson)) {
                $consecutiveFailures++
                $lastError = "Empty response from Azure API - resource may still be initializing"
            }
            else {
                # Success! Parse the response
                $consecutiveFailures = 0
                $response = $responseJson | ConvertFrom-Json -ErrorAction Stop
                
                # Check provisioning state
                $provisioningState = $response.properties.provisioningState
                
                # Fail early if provisioning failed
                if ($provisioningState -in @("Failed", "Canceled")) {
                    $fatalErrorDetected = $true
                    $stopwatch.Stop()
                    $message = "FATAL: AI Foundry provisioning $provisioningState. Identity will not be created. Provisioning state: $provisioningState"
                    Write-Result -PrincipalId "" -ErrorMessage $message -Attempts $attempts -ElapsedSeconds $stopwatch.Elapsed.TotalSeconds
                    exit 0
                }
                
                $principalId = $response.identity.principalId

                if ($principalId) {
                    $stopwatch.Stop()
                    Write-Result -PrincipalId $principalId -ErrorMessage "" -Attempts $attempts -ElapsedSeconds $stopwatch.Elapsed.TotalSeconds
                    exit 0
                }
                else {
                    $lastError = "Resource succeeded but identity.principalId is null - identity replication in progress"
                }
            }
        }
        catch {
            $consecutiveFailures++
            $lastError = "Exception: $($_.Exception.Message)"
        }

        # Check timeout
        if ((Get-Date) -ge $deadline) {
            $stopwatch.Stop()
            $message = "TIMEOUT: Identity not available after $timeoutSeconds seconds ($attempts attempts). Last error: $lastError. Consider: 1) Check AI Foundry deployment succeeded, 2) Increase timeout via TF_VAR_ai_foundry_identity_wait_seconds, 3) Verify Azure subscription limits"
            Write-Result -PrincipalId "" -ErrorMessage $message -Attempts $attempts -ElapsedSeconds $stopwatch.Elapsed.TotalSeconds
            exit 0
        }

        # Adaptive sleep with progress indicator
        $remainingSeconds = [math]::Ceiling(($deadline - (Get-Date)).TotalSeconds)
        Start-Sleep -Seconds $currentPollInterval
    }
}
catch {
    $message = "Unexpected error while polling AI Foundry identity: $($_.Exception.Message)"
    Write-Result -PrincipalId "" -ErrorMessage $message -Attempts 0 -ElapsedSeconds 0
    exit 0
}
