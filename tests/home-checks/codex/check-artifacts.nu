# ==================================================================================================
# Codex Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify the generated profile TOMLs, model catalog JSON, and codex-switch binary.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  let gw_gpt = open $artifacts.gwGptProfile
  assert equal $gw_gpt.model "openai/gpt-6.2-sol"
  assert equal $gw_gpt.model_provider "my-gateway"
  assert equal $gw_gpt.web_search "disabled"
  assert ($gw_gpt.model_auto_compact_token_limit > 0)

  let gw_local = open $artifacts.gwLocalProfile
  assert equal $gw_local.model "local/coder"
  assert equal $gw_local.model_provider "my-gateway"
  assert ("model_auto_compact_token_limit" not-in $gw_local)

  let local_catalog = open $gw_local.model_catalog_json
  let local_slugs = $local_catalog.models | get slug
  assert ("local/coder" in $local_slugs)
  assert ("local/writer" in $local_slugs)

  let switch_help = ^$artifacts.codexSwitch --help | complete
  assert equal $switch_help.exit_code 0 $switch_help.stderr
  assert ($switch_help.stdout | str contains "codex-switch")
}
