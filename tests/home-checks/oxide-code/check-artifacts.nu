# ==================================================================================================
# Oxide Code Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# --------------------------------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------------------------------

def parse-profile [path: string]: nothing -> record {
  let raw = (open --raw $path)
  let matched = ($raw | parse --regex '(?s)^---\n(?<frontmatter>.*?)\n---\n\n(?<body>.*)$')
  assert equal ($matched | length) 1 $"invalid frontmatter in ($path)"
  let parts = ($matched | first)
  {
    frontmatter: ($parts.frontmatter | from yaml)
    body: ($parts.body | str trim)
  }
}

# --------------------------------------------------------------------------------------------------
# config.toml
# --------------------------------------------------------------------------------------------------

def check-config [
  config: record
  minimal_config: record
  workmux_disabled_config: record
  local_mcp_command: string
  data_home: string
  minimal_data_home: string
] {
  assert ("statusline" not-in $config)
  assert ("statusline" not-in $minimal_config)

  assert equal $config.guard.file_edits.enabled true
  assert equal $config.guard.auto_classifier.enabled true
  assert equal $config.guard.auto_classifier.model "work-claude/mini"
  assert equal $minimal_config.guard.file_edits.enabled true
  assert equal $minimal_config.guard.auto_classifier.enabled true
  assert ("model" not-in $minimal_config.guard.auto_classifier)

  assert equal $config.mcp.startup_timeout_ms 120000
  assert equal $config.mcp.servers.Local.command $local_mcp_command
  assert ($config.mcp.servers.Local.command | str ends-with "/bin/local-mcp")
  assert ("timeout_ms" not-in $config.mcp.servers.Local)
  assert ("Excluded" not-in $config.mcp.servers)
  assert ("mcp" not-in $minimal_config)

  assert equal $config.models.work-claude.model "gw/primary"
  assert equal $config.models.work-claude.extends "claude-opus-5-5"
  assert ("context_window" not-in $config.models.work-claude)
  assert ("max_output_tokens" not-in $config.models.work-claude)
  assert equal $config.models.work-claude.pricing.input 15.0

  let sonnet = ($config.models | get "work-claude/standard")
  assert equal $sonnet.model "anthropic/claude-sonnet-5-5"
  assert ("extends" not-in $sonnet)
  assert ("context_window" not-in $sonnet)
  assert ("max_output_tokens" not-in $sonnet)
  assert ("pricing" not-in $sonnet)

  let edit_hooks = (
    $config.hooks
    | where {|h| $h.event == "PostToolUse" and ($h.matchers? | default []) == ["edit" "write"] }
  )
  assert (
    $edit_hooks
    | any {|h| $h.command == [$"($data_home)/agents-nix/hooks/oxide-code-auto-format"] }
  )
  assert (
    $edit_hooks
    | any {|h| $h.command == [$"($data_home)/agents-nix/hooks/oxide-code-comment-gate"] }
  )
  assert (
    $config.hooks
    | any {|h|
      (
        $h.event == "PromptWait"
        and ($h.matchers? | default []) == ["permission_confirm"]
        and $h.command == ["workmux" "set-window-status" "waiting"]
      )
    }
  )
  assert ($config.hooks | any {|h| ($h.command | first) == "workmux" })
  assert ($config.hooks | all {|h| $h.event != "PermissionRequest" })

  assert (
    $minimal_config.hooks
    | any {|h| $h.command == [$"($minimal_data_home)/agents-nix/hooks/oxide-code-auto-format"] }
  )
  assert (
    $minimal_config.hooks
    | all {|h|
      (
        $h.event != "PromptWait"
        and ($h.command | first) != "workmux"
        and not (($h.command | first) | str ends-with "/oxide-code-comment-gate")
      )
    }
  )

  assert (
    $workmux_disabled_config.hooks
    | all {|h| $h.event != "PromptWait" and ($h.command | first) != "workmux" }
  )
}

# --------------------------------------------------------------------------------------------------
# Subagent profiles
# --------------------------------------------------------------------------------------------------

def check-profiles [profiles: record, minimal_profiles: record] {
  let reviewer = (parse-profile $profiles.reviewer)
  assert equal $reviewer.frontmatter.read_only true
  assert ($reviewer.body | is-not-empty)

  let impl = (parse-profile $profiles.implementer)
  assert ("model" in $impl.frontmatter)
  assert ("read_only" not-in $impl.frontmatter)
  assert ($impl.body | is-not-empty)

  let minimal_impl = (parse-profile $minimal_profiles.implementer)
  assert ("model" not-in $minimal_impl.frontmatter)
}

# --------------------------------------------------------------------------------------------------
# Custom models.toml and partial overlays
# --------------------------------------------------------------------------------------------------

def check-custom-models [models: list, custom_config: record] {
  assert equal ($models | length) 2

  let custom = $models | where id == "custom-coder" | first
  assert equal $custom.provider_wire "openai"
  assert equal $custom.context_window 128000
  assert equal $custom.max_output_tokens 16384
  assert equal $custom.pricing.input 3.0
  assert equal $custom_config.models.custom-dev.context_window 128000
  assert equal $custom_config.models.custom-dev.max_output_tokens 16384
  assert equal $custom_config.models.custom-dev.pricing.input 3.0
  assert ("extends" not-in $custom_config.models.custom-dev)

  let overlay = $models | where id == "claude-opus-5-5" | first
  assert equal $overlay {
    id: "claude-opus-5-5"
    max_attachment_bytes: 10485760
  }
  assert ("extends" not-in $custom_config.models.builtin-dev)
  assert ("context_window" not-in $custom_config.models.builtin-dev)
  assert ("max_output_tokens" not-in $custom_config.models.builtin-dev)
  assert ("pricing" not-in $custom_config.models.builtin-dev)
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Verify generated config.toml, profiles, custom models.toml, and multi-CA config.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  check-config (open $artifacts.configToml) (open $artifacts.minimalConfigToml) (
    open $artifacts.workmuxDisabledConfigToml
  ) $artifacts.localMcpCommand $artifacts.dataHome $artifacts.minimalDataHome
  check-profiles $artifacts.profiles $artifacts.minimalProfiles
  check-custom-models (open $artifacts.customModelsToml).models (
    open $artifacts.customModelsConfigToml
  )

  let multi_ca = open $artifacts.multiCaConfigToml
  assert equal $multi_ca.providers.prof-a.extra_ca_certs ["/run/secrets/ca-a.pem"]
  assert equal $multi_ca.providers.prof-b.extra_ca_certs ["/run/secrets/ca-b.pem"]
}
