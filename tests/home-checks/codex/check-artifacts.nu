# ==================================================================================================
# Codex Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify the generated profile TOMLs, model catalog JSONs, and codex-switch binary.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  let gw_gpt = open $artifacts.gwGptProfile
  assert equal $gw_gpt.model "openai/gpt-6.3-astra"
  assert equal $gw_gpt.model_provider "my-gateway"
  assert equal $gw_gpt.web_search "disabled"
  assert ($gw_gpt.model_auto_compact_token_limit > 0)

  let gpt_catalog = open $gw_gpt.model_catalog_json
  let gpt_slugs = $gpt_catalog.models | get slug
  assert ($gw_gpt.model in $gpt_slugs)
  assert ($gpt_slugs | all { str starts-with "openai/" })

  let gw_local = open $artifacts.gwLocalProfile
  assert equal $gw_local.model "local/coder"
  assert equal $gw_local.model_provider "my-gateway"
  assert ("model_auto_compact_token_limit" not-in $gw_local)

  let local_catalog = open $gw_local.model_catalog_json
  let local_slugs = $local_catalog.models | get slug
  assert ("local/coder" in $local_slugs)
  let local_coder = $local_catalog.models | where slug == "local/coder" | first
  assert equal $local_coder.input_modalities ["text" "image"]

  let renamed = open $artifacts.renamedProfile
  assert equal $renamed.model "custom/renamed-gpt"
  assert equal $renamed.model_provider "renamed-gw"

  let renamed_catalog = open $renamed.model_catalog_json
  let renamed_slugs = $renamed_catalog.models | get slug
  assert ($renamed_slugs | is-not-empty)
  assert ($renamed_slugs | all { not ($in | str starts-with "custom/") })
  assert equal $gpt_slugs ($renamed_slugs | each { $"openai/($in)" })

  let switch_help = ^$artifacts.codexSwitch --help | complete
  assert equal $switch_help.exit_code 0 $switch_help.stderr
  assert ($switch_help.stdout | str contains "codex-switch")
}
