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
  let reviewer = (parse-profile $profiles.reviewer)
  assert equal ($reviewer.frontmatter | select name model reasoning_effort read_only) {
    name: "reviewer"
    model: "work-claude/flagship"
    reasoning_effort: "high"
    read_only: true
  }
  assert ($reviewer.body | is-not-empty)

  let doc_writer = (parse-profile $profiles.doc-writer)
  assert equal ($doc_writer.frontmatter | select name model reasoning_effort) {
    name: "doc-writer"
    model: "work-claude/prose"
    reasoning_effort: "high"
  }
  assert ("read_only" not-in $doc_writer.frontmatter)
  assert ($doc_writer.body | is-not-empty)

  let impl = (parse-profile $profiles.implementer)
  assert equal ($impl.frontmatter | select name model reasoning_effort tools skills max_turns) {
    name: "implementer"
    model: "work-claude/standard"
    reasoning_effort: "medium"
    tools: "read, edit"
    skills: "git-workflow"
    max_turns: 25
  }
  assert ("read_only" not-in $impl.frontmatter)
  assert ($impl.body | is-not-empty)

  let minimal_impl_fm = (parse-profile $minimal_profiles.implementer).frontmatter
  assert ("model" not-in $minimal_impl_fm)
  assert ("reasoning_effort" not-in $minimal_impl_fm)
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
}

# --------------------------------------------------------------------------------------------------
# mcp.toml
# --------------------------------------------------------------------------------------------------

def check-mcp [mcp: record, local_mcp_command: string] {
  assert ($mcp.servers.Local.command | str ends-with "/bin/local-mcp")
  assert equal $mcp.servers.Local {
    command: $local_mcp_command
    timeout_ms: 120000
  }
  assert equal $mcp.servers.Remote {
    url: "https://mcp.example.test/mcp"
    timeout_ms: 120000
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
