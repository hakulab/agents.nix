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
  assert ("default_model" not-in $config)
  assert ("default_model" not-in $minimal_config)
  assert ("guard" not-in $config)
  assert ("guard" not-in $minimal_config)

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
    assert equal $drop_in.default_model $case.name
    assert equal $drop_in.guard.auto_classifier.model $case.auto_classifier
    assert ("enabled" not-in $drop_in.guard.auto_classifier)
    assert ("file_edits" not-in $drop_in.guard)
  }

  let work_profiles = ($bundles.workClaude | path join "profiles")
  for expected in [
    {
      name: "architect"
      read_only: true
      skills: "plan"
    }
    {
      name: "debugger"
      read_only: false
      skills: "debug"
    }
    {
      name: "implementer"
      read_only: false
      skills: "git-workflow"
    }
    {
      name: "reviewer"
      read_only: true
      skills: "review"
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
    assert equal $fm.skills $expected.skills $"skills for ($expected.name)"
    assert ($profile.body | is-not-empty) $"body for ($expected.name)"
  }

  let codex_impl = (parse-profile ($bundles.openaiCodex | path join "profiles" "implementer.md"))
  assert ($codex_impl.frontmatter.model | str starts-with "openai-codex")
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Verify generated config.toml, profile bundles, multi-CA config, proxy wrapper, and ox-switch.
def main [] {
  hide-env --ignore-errors HTTPS_PROXY NO_PROXY
  let artifacts = $env.ARTIFACTS | from json

  check-config (open $artifacts.configToml) (open $artifacts.minimalConfigToml) (
    open $artifacts.workmuxDisabledConfigToml
  ) $artifacts.localMcpCommand $artifacts.dataHome $artifacts.minimalDataHome
  check-profile-bundles $artifacts.profileBundles

  let multi_ca = open $artifacts.multiCaConfigToml
  assert equal $multi_ca.providers.prof-a.extra_ca_certs ["/run/secrets/ca-a.pem"]
  assert equal $multi_ca.providers.prof-b.extra_ca_certs ["/run/secrets/ca-b.pem"]

  let proxy_run = ^$artifacts.standaloneProxyWrapper acp | complete
  assert equal $proxy_run.exit_code 0 $proxy_run.stderr
  let proxy_lines = $proxy_run.stdout | split row "\n"
  assert equal ($proxy_lines | get 0) "https://proxy.example.test"
  let no_proxy = $proxy_lines | get 1 | split row ","
  assert ("direct.example.test" in $no_proxy)
  assert (($no_proxy | length) > 1)
  assert equal ($proxy_lines | skip 2) ["acp" ""]

  let switch_help = ^$artifacts.oxSwitch --help | complete
  assert equal $switch_help.exit_code 0 $switch_help.stderr
  assert ($switch_help.stdout | str contains "ox-switch")
}
