@description('Name of the VMSS to attach the GitHub Runner installation extension to.')
param vmssName string

@description('GitHub organization or user name owning the repository.')
param githubOwner string

@description('GitHub repository name for runner registration (use organization name for org-level runners).')
param githubRepo string

@description('GitHub PAT with repo or admin:org scope for runner registration.')
@secure()
param githubToken string

@description('Runner group name (optional, defaults to "Default").')
param runnerGroup string = 'Default'

@description('Custom runner labels (comma-separated, e.g., "azure,linux,x64").')
param runnerLabels string = 'azure,linux,x64'

@description('Runner name prefix (will be suffixed with instance ID).')
param runnerNamePrefix string = 'azure-runner'

@description('GitHub Actions runner version (e.g., "2.311.0" or "latest").')
param runnerVersion string = 'latest'

@description('Optional. Enable runner auto-update.')
param enableAutoUpdate bool = true

@description('Script storage location URL. MUST be accessible from Build VMSS subnet. For enterprise compliance, use Azure Storage Blob with private endpoint URL and SAS token. Example: https://<storage-account>.blob.core.windows.net/scripts/install-github-runner.sh?<sas-token>')
param scriptUrl string = ''

resource vmssExtension 'Microsoft.Compute/virtualMachineScaleSets/extensions@2024-07-01' = {
  name: '${vmssName}/GitHubRunnerInstall'
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.1'
    autoUpgradeMinorVersion: true
    settings: {
      skipDos2Unix: false
    }
    protectedSettings: {
      commandToExecute: 'bash install-github-runner.sh "${githubOwner}" "${githubRepo}" "${githubToken}" "${runnerGroup}" "${runnerLabels}" "${runnerNamePrefix}" "${runnerVersion}" "${enableAutoUpdate}"'
      fileUris: [
        scriptUrl
      ]
    }
  }
}
