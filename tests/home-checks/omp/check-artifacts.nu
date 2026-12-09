# ==================================================================================================
# OMP Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify the generated models.yml, profile YAML, omp-switch, and wrapped omp binary.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  let profile = open $artifacts.workClaudeProfile
  assert equal $profile.modelRoles.flagship "my-gateway-anthropic/gw/claude-opus-5-5:high"
  assert equal $profile.modelRoles.prose "my-gateway-google/google/gemini-4-neon:high"
  assert equal $profile.modelRoles.plan "@flagship"
  assert equal $profile.compaction.enabled true
  assert equal $profile.compaction.modelThresholds."my-gateway-anthropic/gw/claude-opus-5-5" 400000

  let models_path = (
    $artifacts.modelsActivation
    | parse --regex '(?<path>/nix/store/[^\s]+omp-models\.yml)'
    | get 0.path
  )
  let models = open $models_path
  let anthropic = $models.providers."my-gateway-anthropic"
  assert equal $anthropic.baseUrl "https://gw.example.test/anthropic"
  assert equal $anthropic.auth "apiKey"
  assert ($anthropic.apiKey | str contains "/run/secrets/gw-omp")
  assert equal $anthropic.compat.supportsLongCacheRetention true
  assert ("gw/claude-opus-5-5" in ($anthropic.models | get id))

  let switch_help = ^$artifacts.ompSwitch --help | complete
  assert equal $switch_help.exit_code 0 $switch_help.stderr
  assert ($switch_help.stdout | str contains "omp-switch")

  let omp_run = ^$artifacts.ompWrapper --version | complete
  assert equal $omp_run.exit_code 0 $omp_run.stderr
  let omp_args = $omp_run.stdout | str trim | lines
  assert equal ($omp_args | get 0) "--config"
  assert (($omp_args | get 1) | str ends-with "-omp-settings.yml")
  assert equal ($omp_args | get 2) "--config"
  assert (($omp_args | get 3) | str ends-with "-omp-permissions.yml")
  assert equal ($omp_args | get 4) "--version"
}
