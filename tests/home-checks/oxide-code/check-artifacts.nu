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
  let expected_statusline = {
    enabled: true
    style: "pill"
    left: ["model" "context"]
    right: ["status" "expanded"]
    context_thresholds: {
      warn_pct: 50
      error_pct: 80
    }
  }

  assert equal $config.tui {preset: "nerd"}
  assert equal $config.statusline $expected_statusline
  assert equal $minimal_config.tui {preset: "nerd"}
  assert equal $minimal_config.statusline $expected_statusline
  assert equal $config.default_model "work-claude"

  let anthropic = $config.providers."my-gateway-anthropic"
  assert equal $anthropic {
    wire: "anthropic"
    base_url: "https://gw.example.test/anthropic"
    api_key_file: "/run/secrets/gw-ox"
    extra_headers: {
      x-tenant: "acme"
    }
    extra_ca_certs: ["/run/secrets/gw-ca.pem"]
  }

  let google = $config.providers."my-gateway-google"
  assert equal $google {
    wire: "openai"
    base_url: "https://gw.example.test/openai"
    api_key_file: "/run/secrets/gw-ox"
    extra_headers: {
      x-tenant: "acme"
    }
    extra_ca_certs: ["/run/secrets/gw-ca.pem"]
  }

  assert equal ($config.models.work-claude | select provider model reasoning_effort) {
    provider: "my-gateway-anthropic"
    model: "gw/primary"
    reasoning_effort: "medium"
  }
  assert equal ($config.models."work-claude/flagship" | select provider model reasoning_effort) {
    provider: "my-gateway-anthropic"
    model: "gw/primary"
    reasoning_effort: "high"
  }
  assert equal ($config.models."work-claude/prose" | select provider model reasoning_effort) {
    provider: "my-gateway-google"
    model: "alt/writer"
    reasoning_effort: "high"
  }
  assert equal $config.profiles.work-claude "work-claude"

  let expected_hooks = [
    {
      event: "PostToolUse"
      matchers: ["edit" "write"]
      timeout_ms: 120000
      command: [$"($data_home)/agents-nix/hooks/oxide-code-auto-format"]
    }
    {
      event: "PostToolUse"
      matchers: ["edit" "write"]
      timeout_ms: 100000
      command: [$"($data_home)/agents-nix/hooks/oxide-code-comment-gate"]
    }
    {
      event: "PromptWait"
      timeout_ms: 10000
      command: [$"($data_home)/agents-nix/hooks/oxide-code-workmux-prompt-wait"]
    }
    {
      event: "SessionStart"
      command: ["workmux" "register-agent"]
    }
    {
      event: "UserPromptSubmit"
      command: ["workmux" "set-window-status" "working"]
    }
    {
      event: "PostToolUse"
      command: ["workmux" "set-window-status" "working"]
    }
    {
      event: "SubagentStop"
      command: ["workmux" "set-window-status" "working"]
    }
    {
      event: "Stop"
      command: ["workmux" "set-window-status" "done"]
    }
  ]
  assert equal $config.hooks $expected_hooks
  assert ($config.hooks | all {|hook| $hook.event != "PermissionRequest" })

  assert equal $minimal_config.hooks [
    {
      event: "PostToolUse"
      matchers: ["edit" "write"]
      timeout_ms: 120000
      command: [$"($minimal_data_home)/agents-nix/hooks/oxide-code-auto-format"]
    }
  ]

  assert (
    $workmux_disabled_config.hooks
    | all {|hook| $hook.event != "PromptWait" and ($hook.command | first) != "workmux" }
  )
}

# --------------------------------------------------------------------------------------------------
# guard.toml
# --------------------------------------------------------------------------------------------------

def check-guard [guard: record, minimal_guard: record] {
  assert equal $guard {
    auto_classifier: {
      enabled: true
      model: "work-claude/mini"
    }
  }
  assert equal $minimal_guard {
    auto_classifier: {
      enabled: true
    }
  }
}

# --------------------------------------------------------------------------------------------------
# Subagent profiles
# --------------------------------------------------------------------------------------------------

def check-profiles [profiles: record, minimal_profiles: record] {
  let expected_roles = [
    [role model effort read_only];
    ["architect" "work-claude/flagship" "high" true]
    ["debugger" "work-claude/flagship" "high" false]
    ["doc-writer" "work-claude/prose" "high" false]
    ["implementer" "work-claude/standard" "medium" false]
    ["operator" "work-claude/mini" "low" false]
    ["researcher" "work-claude/mini" "low" true]
    ["reviewer" "work-claude/flagship" "high" true]
    ["tester" "work-claude/flagship" "high" false]
    ["usability-reviewer" "work-claude/flagship" "high" true]
  ]

  for case in $expected_roles {
    let parsed = (parse-profile ($profiles | get $case.role))
    let fm = $parsed.frontmatter

    assert equal $fm.name $case.role $case.role
    assert ($fm.description | str trim | is-not-empty) $case.role
    assert equal $fm.model $case.model $case.role
    assert equal $fm.reasoning_effort $case.effort $case.role
    if $case.read_only {
      assert equal $fm.read_only true $case.role
    } else {
      assert ("read_only" not-in $fm) $case.role
    }
    assert ($parsed.body | is-not-empty) $case.role

    let minimal = (parse-profile ($minimal_profiles | get $case.role))
    let minimal_fm = $minimal.frontmatter

    assert equal $minimal_fm.name $case.role $"minimal ($case.role)"
    assert ($minimal_fm.description | str trim | is-not-empty) $"minimal ($case.role)"
    assert ("model" not-in $minimal_fm) $"minimal ($case.role)"
    assert ("reasoning_effort" not-in $minimal_fm) $"minimal ($case.role)"
    if $case.read_only {
      assert equal $minimal_fm.read_only true $"minimal ($case.role)"
    } else {
      assert ("read_only" not-in $minimal_fm) $"minimal ($case.role)"
    }
    assert ($minimal.body | is-not-empty) $"minimal ($case.role)"
  }

  let impl_fm = (parse-profile $profiles.implementer).frontmatter
  assert equal ($impl_fm | select tools skills max_turns) {
    tools: "read, edit"
    skills: "git-workflow"
    max_turns: 25
  }
  let minimal_impl_fm = (parse-profile $minimal_profiles.implementer).frontmatter
  assert ("tools" not-in $minimal_impl_fm)
  assert ("skills" not-in $minimal_impl_fm)
  assert ("max_turns" not-in $minimal_impl_fm)
}

# --------------------------------------------------------------------------------------------------
# models.toml
# --------------------------------------------------------------------------------------------------

def check-models [models: list] {
  let model_keys = $models | each {|entry| $"($entry.provider_wire):($entry.id)" }
  assert equal ($model_keys | length) ($model_keys | uniq | length)

  let opus = $models | where id == "gw/primary" | first
  assert equal ($opus | select id provider_wire pricing) {
    id: "gw/primary"
    provider_wire: "anthropic"
    pricing: {
      input: 15.0
      output: 75.0
      cache_read: 1.5
      cache_write: 18.75
    }
  }

  let neon = $models | where id == "alt/writer" | first
  assert equal ($neon | select id provider_wire pricing) {
    id: "alt/writer"
    provider_wire: "openai"
    pricing: {
      input: 3.0
      output: 15.0
      cache_read: 0.15
      cache_write: 0.0833333333333333
    }
  }
  assert ("pdf" in $neon.input_modalities)
  assert ("xhigh" in $neon.supported_efforts)

  let hydrogen = $models | where id == "gemini-4-hydrogen" | first
  assert equal ($hydrogen | select id provider_wire pricing) {
    id: "gemini-4-hydrogen"
    provider_wire: "openai"
    pricing: {
      input: 1.5
      output: 7.5
      cache_read: 0.075
      cache_write: 0.0833333333333333
    }
  }
  assert ("pdf" in $hydrogen.input_modalities)
  assert ("xhigh" in $hydrogen.supported_efforts)

  let carbon = $models | where id == "gemini-4-carbon" | first
  assert ("pdf" in $carbon.input_modalities)
  assert ("xhigh" not-in $carbon.supported_efforts)
}

# --------------------------------------------------------------------------------------------------
# mcp.toml
# --------------------------------------------------------------------------------------------------

def check-mcp [mcp: record, local_mcp_command: string] {
  assert equal $mcp.defer_tools true
  assert ($mcp.servers.Local.command | str ends-with "/bin/local-mcp")
  assert equal $mcp.servers.Local {
    command: $local_mcp_command
    timeout_ms: 120000
  }
  assert equal $mcp.servers.Remote {
    url: "https://mcp.example.test/mcp"
    timeout_ms: 120000
  }
  assert equal $mcp.servers.SecureRemote {
    url: "https://secure.example.test/mcp"
    timeout_ms: 120000
    headers: {
      X-Custom: "demo"
    }
    header_files: {
      X-Secret: "/run/secrets/mcp-header"
    }
    bearer_token_file: "/run/secrets/mcp-bearer"
    auth_command: ["example-auth" "--token"]
    extra_ca_certs: ["/run/secrets/mcp-ca.pem"]
    no_proxy: true
    startup_timeout_ms: 45000
  }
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
