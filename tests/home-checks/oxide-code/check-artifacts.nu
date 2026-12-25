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
  assert equal $config.guard.auto_classifier.model "work-claude/mini"
  assert ("model" not-in $minimal_config.guard.auto_classifier)

  assert equal $config.sandbox.writable_paths ["$XDG_DATA_HOME/agent-memory"]
  assert ("sandbox" not-in $minimal_config)

  assert equal $config.statusline.git.show_worktree true
  assert ("statusline" not-in $minimal_config)
  assert ("statusline" not-in $workmux_disabled_config)

  assert equal $config.mcp.servers.Local.command $local_mcp_command
  assert ("Excluded" not-in $config.mcp.servers)
  assert ("mcp" not-in $minimal_config)

  assert equal $config.models.work-claude.extends "claude-opus-5-5"
  assert equal $config.models.work-claude.pricing.input 15.0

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
  assert ($config.hooks | all {|h| $h.event != "PermissionRequest" })

  assert (
    $minimal_config.hooks
    | any {|h| $h.command == [$"($minimal_data_home)/agents-nix/hooks/oxide-code-auto-format"] }
  )
  assert (
    $minimal_config.hooks
    | all {|h|
      (
        ($h.command | first) != "workmux"
        and not (($h.command | first) | str ends-with "/oxide-code-comment-gate")
      )
    }
  )

  assert (
    $workmux_disabled_config.hooks
    | all {|h| ($h.command | first) != "workmux" }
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
# Entry point
# --------------------------------------------------------------------------------------------------

# Verify generated config.toml, profiles, and multi-CA config.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  check-config (open $artifacts.configToml) (open $artifacts.minimalConfigToml) (
    open $artifacts.workmuxDisabledConfigToml
  ) $artifacts.localMcpCommand $artifacts.dataHome $artifacts.minimalDataHome
  check-profiles $artifacts.profiles $artifacts.minimalProfiles

  let multi_ca = open $artifacts.multiCaConfigToml
  assert equal $multi_ca.providers.prof-a.extra_ca_certs ["/run/secrets/ca-a.pem"]
  assert equal $multi_ca.providers.prof-b.extra_ca_certs ["/run/secrets/ca-b.pem"]
}
