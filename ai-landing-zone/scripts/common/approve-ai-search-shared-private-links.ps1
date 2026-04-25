[CmdletBinding()]
param(
  [Parameter(Mandatory = $false)]
  [string] $StorageAccountResourceId = '',

  [Parameter(Mandatory = $false)]
  [string] $OpenAiAccountResourceId = '',

  # Matches the requestMessage used when creating shared private link resources.
  # We filter approvals by this prefix to avoid approving unrelated pending connections.
  [Parameter(Mandatory = $false)]
  [string] $RequestMessagePrefix = 'AI Landing Zone: allow Azure AI Search access to',

  [Parameter(Mandatory = $false)]
  [int] $MaxAttempts = 12,

  [Parameter(Mandatory = $false)]
  [int] $SleepSeconds = 10
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($StorageAccountResourceId) -and [string]::IsNullOrWhiteSpace($OpenAiAccountResourceId)) {
  Write-Host "No target resource IDs provided. Nothing to approve."
  exit 0
}

function Assert-AzCli {
  $az = Get-Command -Name az -ErrorAction SilentlyContinue
  if (-not $az) {
    throw "Azure CLI ('az') not found in PATH. Install Azure CLI and ensure 'az' is available."
  }
}

function Get-PendingPrivateEndpointConnectionIds {
  param(
    [Parameter(Mandatory = $true)]
    [string] $TargetResourceId,

    [Parameter(Mandatory = $true)]
    [string] $DescriptionPrefix
  )

  # NOTE: 'az network private-endpoint-connection list --id <resourceId>' works for resources that expose privateEndpointConnections.
  # We filter only Pending connections with a description matching our SPL requestMessage prefix.
  $query = "[?properties.privateLinkServiceConnectionState.status=='Pending' && contains(properties.privateLinkServiceConnectionState.description, '$DescriptionPrefix')].id"

  $ids = & az network private-endpoint-connection list --id $TargetResourceId --query $query -o tsv 2>$null
  if ($LASTEXITCODE -ne 0) {
    return , @()
  }

  if ([string]::IsNullOrWhiteSpace($ids)) {
    return , @()
  }

  # Force array output even for single results to avoid .Count issues
  # Use comma operator to prevent PowerShell from unwrapping single-element arrays
  $lines = $ids -split "`n"
  $trimmed = @()
  foreach ($line in $lines) {
    $t = $line.Trim()
    if ($t) {
      $trimmed += $t
    }
  }
  return , $trimmed
}

function Approve-PrivateEndpointConnections {
  param(
    [Parameter(Mandatory = $true)]
    [string] $TargetResourceId,

    [Parameter(Mandatory = $true)]
    [string] $DescriptionPrefix
  )

  $approvedAny = $false

  for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
    $pendingIds = Get-PendingPrivateEndpointConnectionIds -TargetResourceId $TargetResourceId -DescriptionPrefix $DescriptionPrefix

    # Defensive check: use -not or explicit null/empty check instead of .Count
    # to handle cases where PowerShell returns $null or scalar instead of array
    if (-not $pendingIds -or $pendingIds.Length -eq 0) {
      return $approvedAny
    }

    # Ensure we iterate as array even if single element
    foreach ($pecId in @($pendingIds)) {
      try {
        Write-Host ("Approving private endpoint connection: {0}" -f $pecId)
        & az network private-endpoint-connection approve --id $pecId --description 'Approved by AI Landing Zone automation' | Out-Null
        if ($LASTEXITCODE -eq 0) {
          $approvedAny = $true
        } else {
          Write-Warning ("Approval command returned exit code {0} for {1}" -f $LASTEXITCODE, $pecId)
        }
      } catch {
        Write-Warning ("Failed to approve connection {0}: {1}" -f $pecId, $_.Exception.Message)
      }
    }

    Start-Sleep -Seconds $SleepSeconds
  }

  return $approvedAny
}

Assert-AzCli

Write-Host "Attempting SPL auto-approval (best-effort)."
Write-Host "- Storage target: $StorageAccountResourceId"
Write-Host "- OpenAI/Foundry target: $OpenAiAccountResourceId"
Write-Host "- Filter prefix: $RequestMessagePrefix"

$storageApproved = $false
$openAiApproved = $false

if (-not [string]::IsNullOrWhiteSpace($StorageAccountResourceId)) {
  try {
    $storageApproved = Approve-PrivateEndpointConnections -TargetResourceId $StorageAccountResourceId -DescriptionPrefix $RequestMessagePrefix
  } catch {
    Write-Warning "Storage approval step failed: $($_.Exception.Message)"
  }
}

if (-not [string]::IsNullOrWhiteSpace($OpenAiAccountResourceId)) {
  try {
    $openAiApproved = Approve-PrivateEndpointConnections -TargetResourceId $OpenAiAccountResourceId -DescriptionPrefix $RequestMessagePrefix
  } catch {
    Write-Warning "OpenAI/Foundry approval step failed: $($_.Exception.Message)"
  }
}

if (-not $storageApproved -and -not $openAiApproved) {
  Write-Host "No matching pending private endpoint connections found (or insufficient permissions)."
} else {
  Write-Host "SPL auto-approval completed."
}
