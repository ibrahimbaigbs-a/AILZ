locals {
  apim_default_role_assignments = {}

  # Hybrid naming: Allow explicit override (for migration from v2) or use random suffix (production-ready)
  # Default format: apim-<workload>-<env>-<location>-<random6>
  # Example: apim-ailz-dev-eus2-a8k2m9
  apim_name = coalesce(
    try(var.apim_definition.name, null),                                                                                    # Explicit override (e.g., for v2 migration)
    try(lookup(local.caf_resource_names, "apiManagement", "") != "" ? local.caf_resource_names.apiManagement : null, null), # CAF override (skip if empty)
    format("apim-%s-%s", local.caf_unique_seed, random_string.soft_delete_suffix.result)                                    # Default: random suffix
  )
  apim_role_assignments = merge(
    local.apim_default_role_assignments,
    try(var.apim_definition.role_assignments, {})
  )
}
