# ==================================================================================================
# OMP Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify the generated models.yml, profile YAML, omp-switch, and wrapped omp binary.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  let profile = open $artifacts.workClaudeProfile
  assert equal $profile.modelRoles.flagship "my-gateway-anthropic/gw/primary:high"
  assert equal $profile.modelRoles.prose "my-gateway-google/alt/writer:high"
  assert equal $profile.compaction.modelThresholds."my-gateway-anthropic/gw/primary" 400000

  let google_ai_ultra = open $artifacts.googleAiUltraProfile
  assert equal $google_ai_ultra.modelRoles.default "google-ai-ultra/gemini-4-neon:medium"
  assert equal $google_ai_ultra.modelRoles.flagship "google-ai-ultra/gemini-4-neon:high"
  assert equal $google_ai_ultra.modelRoles.standard "google-ai-ultra/gemini-4-neon:medium"
  assert equal $google_ai_ultra.modelRoles.mini "google-ai-ultra/gemini-helium:low"
  assert equal $google_ai_ultra.modelRoles.prose "google-ai-ultra/gemini-4-neon:high"
  assert equal $google_ai_ultra.compaction.modelThresholds."google-ai-ultra/gemini-4-neon" 400000
  assert equal $google_ai_ultra.compaction.modelThresholds."google-ai-ultra/gemini-helium" 400000

  let openai_codex = open $artifacts.openaiCodexProfile
  assert equal $openai_codex.modelRoles.default "openai-codex/gpt-6.3-astra:medium"
  assert equal $openai_codex.modelRoles.flagship "openai-codex/gpt-6.3-astra:high"
  assert equal $openai_codex.modelRoles.standard "openai-codex/gpt-6.3-astra:medium"
  assert equal $openai_codex.modelRoles.mini "openai-codex/gpt-6.1-terra:low"
  assert equal $openai_codex.modelRoles.prose "openai-codex/gpt-6.3-astra:high"
  assert equal $openai_codex.compaction.modelThresholds."openai-codex/gpt-6.3-astra" 272000
  assert equal $openai_codex.compaction.modelThresholds."openai-codex/gpt-6.1-terra" 272000

  let claude_builtin = open $artifacts.claudeBuiltinProfile
  assert equal $claude_builtin.modelRoles.default "anthropic/claude-opus-5-5:medium"
  assert equal $claude_builtin.modelRoles.flagship "anthropic/claude-opus-5-5:high"
  assert equal $claude_builtin.modelRoles.standard "anthropic/claude-sonnet-5-5:medium"
  assert equal $claude_builtin.modelRoles.mini "anthropic/claude-haiku-5-5:low"
  assert equal $claude_builtin.modelRoles.prose "anthropic/claude-opus-5-5:high"
  assert equal $claude_builtin.compaction.modelThresholds."anthropic/claude-opus-5-5" 400000

  let models_path = (
    $artifacts.modelsActivation
    | parse --regex '(?<path>/nix/store/[^\s]+omp-models\.yml)'
    | get 0.path
  )
  let models = open $models_path
  assert (not ("google-ai-ultra" in $models.providers))
  assert (not ("openai-codex" in $models.providers))
  let anthropic = $models.providers."my-gateway-anthropic"
  assert equal $anthropic.baseUrl "https://gw.example.test/anthropic"
  assert equal $anthropic.auth "apiKey"
  assert ($anthropic.apiKey | str contains "/run/secrets/gw-omp")
  assert ("gw/primary" in ($anthropic.models | get id))

  let google = $models.providers."my-gateway-google"
  let gemini = $google.models | where id == "alt/writer" | first
  assert equal $gemini.input ["text" "image"]

  let agent_memory_ext = open --raw $artifacts.agentMemoryExt
  assert (not ($agent_memory_ext | str contains "@agentMemory@"))
  assert ($agent_memory_ext | str contains "/bin/agent-memory")

  let switch_help = ^$artifacts.ompSwitch --help | complete
  assert equal $switch_help.exit_code 0 $switch_help.stderr
  assert ($switch_help.stdout | str contains "omp-switch")

  let omp_run = ^$artifacts.ompWrapper --version | complete
  assert equal $omp_run.exit_code 0 $omp_run.stderr
  let omp_args = $omp_run.stdout | str trim | lines
  assert equal ($omp_args | get 0) "--config"
  assert (($omp_args | get 1) | str ends-with "-omp-settings.yml")
  let omp_settings = open ($omp_args | get 1)
  assert equal $omp_settings.memory.backend "off"
  assert equal $omp_settings.autolearn.enabled false
  assert equal ($omp_args | get 2) "--config"
  assert (($omp_args | get 3) | str ends-with "-omp-permissions.yml")
  assert equal ($omp_args | get 4) "--version"
}
