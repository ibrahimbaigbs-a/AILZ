# Import Existing Azure Resources into Terraform State
# This script imports pre-existing Azure resources that need to be managed by Terraform

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,
    
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory = $false)]
    [string]$TerraformDir = "."
)

Write-Host "🔄 Importing existing Azure resources into Terraform state..." -ForegroundColor Cyan
Write-Host ""

# Change to Terraform directory
Push-Location $TerraformDir

try {
    # Initialize Terraform if needed
    if (-not (Test-Path ".terraform")) {
        Write-Host "WARNING: Terraform not initialized. Running terraform init..." -ForegroundColor Yellow
        terraform init
        Write-Host ""
    }

    # Import Resource Group
    $rgId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName"
    Write-Host "Importing Resource Group: $ResourceGroupName" -ForegroundColor Green
    Write-Host "   Resource ID: $rgId" -ForegroundColor Gray
    
    terraform import azurerm_resource_group.this $rgId
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "Successfully imported resource group" -ForegroundColor Green
    }
    else {
        Write-Host "Failed to import resource group" -ForegroundColor Red
        exit 1
    }

    Write-Host ""
    Write-Host "Import completed successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "Next steps:" -ForegroundColor Cyan
    Write-Host "  1. Run 'terraform plan' to verify state matches actual resources" -ForegroundColor White
    Write-Host "  2. Run 'terraform apply' to continue deployment" -ForegroundColor White
    Write-Host ""

}
catch {
    Write-Host "Error during import: $_" -ForegroundColor Red
    exit 1
}
finally {
    Pop-Location
}
