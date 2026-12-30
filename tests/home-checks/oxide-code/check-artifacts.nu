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
] {
  assert ("default_model" not-in $config)
  assert ("guard" not-in $config)

  assert equal $minimal_config.providers.openai-codex {
    wire: "openai"
    auth_plugin: "auth-openai"
  }
  assert ("openai-codex" in $minimal_config.models)
  assert ("openai-codex/mini" in $minimal_config.models)

  assert equal $config.sandbox.writable_paths ["$XDG_DATA_HOME/agent-memory"]
  assert ("sandbox" not-in $minimal_config)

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
  assert ($config.hooks | any {|h| ($h.command | first) == "workmux" })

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
# Profile bundles and subagent profiles
# --------------------------------------------------------------------------------------------------

def check-profile-bundles [bundles: record] {
  for case in [
    {
      key: "openaiCodex"
      name: "openai-codex"
      auto_classifier: "openai-codex/mini"
    }
    {
      key: "workClaude"
      name: "work-claude"
      auto_classifier: "work-claude/mini"
    }
    {
      key: "workGoogle"
      name: "work-google"
      auto_classifier: "work-google/mini"
    }
  ] {
    let dir = ($bundles | get $case.key)
    let drop_in = (open ($dir | path join "config.toml"))
    assert equal $drop_in {
      default_model: $case.name
      guard: {
        auto_classifier: {
          model: $case.auto_classifier
        }
      }
    }
  }

  let work_profiles = ($bundles.workClaude | path join "profiles")
  for expected in [
    {
      name: "implementer"
      read_only: false
    }
    {
      name: "reviewer"
      read_only: true
    }
  ] {
    let profile = parse-profile ($work_profiles | path join $"($expected.name).md")
    let fm = $profile.frontmatter
    assert ($fm.model | str starts-with "work-claude") $"model for ($expected.name)"
    if $expected.read_only {
      assert equal $fm.read_only true $"read_only for ($expected.name)"
    } else {
      assert ("read_only" not-in $fm) $"read_only for ($expected.name)"
    }
    assert equal ($fm.skills | describe) "string" $"skills type for ($expected.name)"
    assert ($fm.skills | is-not-empty) $"skills for ($expected.name)"
    assert ($profile.body | is-not-empty) $"body for ($expected.name)"
  }

  let codex_impl = (parse-profile ($bundles.openaiCodex | path join "profiles" "implementer.md"))
  assert ($codex_impl.frontmatter.model | str starts-with "openai-codex")
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Verify generated config.toml, profile bundles, multi-CA config, and ox-switch.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  check-config (open $artifacts.configToml) (open $artifacts.minimalConfigToml) (
    open $artifacts.workmuxDisabledConfigToml
  ) $artifacts.localMcpCommand $artifacts.dataHome
  check-profile-bundles $artifacts.profileBundles

  let multi_ca = open $artifacts.multiCaConfigToml
  assert equal $multi_ca.providers.prof-a.extra_ca_certs ["/run/secrets/ca-a.pem"]
  assert equal $multi_ca.providers.prof-b.extra_ca_certs ["/run/secrets/ca-b.pem"]

  let switch_help = ^$artifacts.oxSwitch --help | complete
  assert equal $switch_help.exit_code 0 $switch_help.stderr
  assert ($switch_help.stdout | str contains "ox-switch")
}
