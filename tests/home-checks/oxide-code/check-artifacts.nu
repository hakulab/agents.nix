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
  data_home: string
  minimal_data_home: string
] {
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
        and $h.command == [$"($data_home)/agents-nix/hooks/oxide-code-workmux-prompt-wait"]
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
# guard.toml
# --------------------------------------------------------------------------------------------------

def check-guard [guard: record, minimal_guard: record] {
  assert equal $guard.auto_classifier.model "work-claude/mini"
  assert ("model" not-in $minimal_guard.auto_classifier)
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
# models.toml
# --------------------------------------------------------------------------------------------------

def check-models [models: list] {
  let model_keys = $models | each {|entry| $"($entry.provider_wire):($entry.id)" }
  assert equal ($model_keys | length) ($model_keys | uniq | length)

  let opus = $models | where id == "gw/primary" | first
  assert equal $opus.pricing.input 15.0
}

# --------------------------------------------------------------------------------------------------
# mcp.toml
# --------------------------------------------------------------------------------------------------

def check-mcp [mcp: record, local_mcp_command: string] {
  assert equal $mcp.servers.Local.command $local_mcp_command
  assert ($mcp.servers.Local.command | str ends-with "/bin/local-mcp")
  assert ("Excluded" not-in $mcp.servers)
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Verify generated config.toml, guard.toml, profiles, models.toml, mcp.toml, and multi-CA config.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  check-config (open $artifacts.configToml) (open $artifacts.minimalConfigToml) (
    open $artifacts.workmuxDisabledConfigToml
  ) $artifacts.dataHome $artifacts.minimalDataHome
  check-guard (open $artifacts.guardToml) (open $artifacts.minimalGuardToml)
  check-profiles $artifacts.profiles $artifacts.minimalProfiles
  check-models (open $artifacts.modelsToml).models
  check-mcp (open $artifacts.mcpToml) $artifacts.localMcpCommand

  let multi_ca = open $artifacts.multiCaConfigToml
  assert equal $multi_ca.providers.prof-a.extra_ca_certs ["/run/secrets/ca-a.pem"]
  assert equal $multi_ca.providers.prof-b.extra_ca_certs ["/run/secrets/ca-b.pem"]
}
