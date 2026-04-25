locals {
  caf_naming_resources = try(var.caf_naming_configuration.resources, {})
  caf_naming_override_names = {
    for alias, override in local.caf_naming_resources : alias => override.name
    if try(override.name, null) != null
  }

  caf_tagging_global_tags = merge(
    coalesce(var.tags, {}),
    coalesce(try(var.caf_tagging_configuration.global.tags, {}), {})
  )

  caf_tagging_resource_overrides = {
    for alias, override in try(var.caf_tagging_configuration.resources, {}) : alias => override.tags
    if try(override.tags, null) != null
  }
}
