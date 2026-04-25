# terraform-azurerm-avm-ptn-aiml-landing-zone

This pattern module creates the full AI/ML landing zone which supports multiple ai project scenarios.

## CAF Naming and Tagging Guidance

- **Bicep deployments** (`bicep/infra/main.bicep`) accept `namingConfiguration` and `taggingConfiguration` objects. Each managed resource exposes an alias (for example `virtualNetwork`, `hubToSpokePeering`, `aiFoundryAccount`, `bingGrounding`) so you can align prefixes, abbreviations, or provide explicit names and tags without editing templates.
- **Terraform deployments** now expose matching inputs: set `caf_naming_configuration` and `caf_tagging_configuration` to supply the same alias-oriented overrides. Provide `resources.<alias>.name` to force a specific name, or `resources.<alias>.tags` to merge per-resource tags with the global tag dictionary.
- Existing constructs such as `name_prefix` and per-resource `*.definition.name` remain in place. The precedence order is `definition.name` → CAF override → generated fallback so existing configurations remain backwards compatible.
- Continue to keep cross-tooling naming plans synchronized when you use custom prefixes or tagging schemes; CAF aliases are shared between Bicep and Terraform so a single configuration block can now drive both.
