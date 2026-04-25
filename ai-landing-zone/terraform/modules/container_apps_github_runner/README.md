# Container Apps GitHub Runner Module

This Terraform module deploys an event-driven Container Apps Job that runs GitHub Actions as ephemeral self-hosted runners.

## Features

- **Event-driven scaling** via KEDA github-runner scaler
- **Scale-to-zero** when idle to minimize costs
- **Ephemeral runners** (single job execution, then exit)
- **VNet integration** for private endpoint access
- **Managed identity** for secure ACR image pull
- **Pay-per-execution** billing model

## Prerequisites

1. **Container Apps Environment**: Must be deployed in the target resource group
2. **Azure Container Registry**: Image must be pre-built and pushed to ACR
3. **GitHub PAT**: Fine-grained token with:
   - Actions: Read and Write
   - Administration: Read and Write (for self-hosted runners)

## Usage

```hcl
module "github_runner" {
  source = "./modules/container_apps_github_runner"

  name                            = "gh-runner-myrepo"
  location                        = "eastus"
  resource_group_name             = "rg-ailz-dev"
  container_apps_environment_id   = "/subscriptions/.../containerAppEnvironments/cae-ailz-dev"
  container_registry_login_server = "myacr.azurecr.io"
  container_image                 = "github-actions-runner:latest"
  github_owner                    = "my-org"
  github_repo                     = "my-repo"
  github_pat                      = var.github_pat

  tags = {
    environment = "dev"
  }
}
```

## Workflow Usage

Target the runner in your GitHub Actions workflows:

```yaml
jobs:
  deploy:
    runs-on: [self-hosted, aca-runner, linux, azure]
    steps:
      - uses: actions/checkout@v4
      # Your deployment steps...
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| name | Name of the Container Apps Job | string | - | yes |
| location | Azure region | string | - | yes |
| resource_group_name | Resource group name | string | - | yes |
| container_apps_environment_id | Container Apps Environment ID | string | - | yes |
| container_registry_login_server | ACR login server | string | - | yes |
| github_owner | GitHub owner/org | string | - | yes |
| github_repo | GitHub repository | string | - | yes |
| github_pat | GitHub PAT (sensitive) | string | - | yes |
| runner_scope | repo or org | string | "repo" | no |
| max_executions | Max concurrent jobs | number | 10 | no |
| min_executions | Min jobs (0 = scale-to-zero) | number | 0 | no |
| cpu | CPU per job | string | "2.0" | no |
| memory | Memory per job | string | "4Gi" | no |

## Outputs

| Name | Description |
|------|-------------|
| job_id | Resource ID of the Container Apps Job |
| job_name | Name of the job |
| runner_labels | Labels for workflow targeting |
| principal_id | Managed identity principal ID |

## Cost Considerations

- **Scale-to-zero**: No charges when idle
- **Pay-per-second**: Only charged during job execution
- **Estimated savings**: ~85% vs always-on VMSS runners

## Limitations

- **No Docker-in-Docker**: Cannot run Docker commands inside the runner
- **Ephemeral only**: State is not persisted between runs
- **ACR dependency**: Requires pre-built image in ACR

## Dedicated Workload Profile Requirements

> **CRITICAL**: When deploying event-driven Container Apps Jobs on a dedicated workload profile (e.g., D4), the workload profile **must** have `min-nodes >= 1`.
>
> With `min-nodes = 0`, a deadlock occurs: KEDA triggers a job execution but the dedicated workload profile has no allocated nodes to schedule the job on. The job remains in a pending/queued state indefinitely because the node auto-scaler doesn't receive a signal to provision nodes from an unscheduled job. The symptom is that jobs remain inactive until manually suspended and resumed (which forces platform reconciliation).
>
> **Fix**: Always configure the dedicated workload profile with `--min-nodes 1` (or `min_nodes = 1` in Terraform) to ensure at least one warm node is available.

## Reference

- [Tutorial: Deploy self-hosted CI/CD runners and agents with Azure Container Apps jobs](https://learn.microsoft.com/en-us/azure/container-apps/tutorial-ci-cd-runners-jobs)
