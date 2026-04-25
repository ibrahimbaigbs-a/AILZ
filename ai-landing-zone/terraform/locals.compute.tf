locals {
  cae_log_analytics_workspace_resource_id            = var.container_app_environment_definition.log_analytics_workspace_resource_id != null ? var.container_app_environment_definition.log_analytics_workspace_resource_id : module.log_analytics_workspace[0].resource_id
  container_app_environment_default_role_assignments = {}
  container_app_environment_name = coalesce(
    try(var.container_app_environment_definition.name, null),
    lookup(local.caf_resource_names, "containerAppEnvironment", format("container-app-env-%s", local.caf_unique_seed))
  )

  # Security Group role assignments for Container Apps Environment (Container Apps Contributor)
  container_app_environment_security_group_role_assignments = {
    for idx, object_id in var.security_group_object_ids : "security_group_${idx}_container_apps_contributor" => {
      role_definition_id_or_name = "Container Apps Contributor"
      principal_id               = object_id
      description                = "Grants Security Group full management of Container Apps, including creation, deletion, and updates"
      principal_type             = "Group"
    }
  }

  container_app_environment_role_assignments = merge(
    local.container_app_environment_default_role_assignments,
    local.container_app_environment_security_group_role_assignments,
    var.container_app_environment_definition.role_assignments
  )
}
