# ==================================================================================================
# Oxide Code Rendered Artifact Assertions
# ==================================================================================================

use std/assert

const ALLOWED_MODEL_COLUMNS = [
  "id"
  "name"
  "provider_wire"
  "context_window"
  "max_output_tokens"
  "supports_reasoning"
  "supported_efforts"
  "input_modalities"
  "max_attachment_bytes"
]

# Verify generated config.toml, models.toml, mcp.toml, and multi-CA config.toml artifacts.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  # ------------------------------------------------------------------------------------------------
  # config.toml
  # ------------------------------------------------------------------------------------------------
  let config = open $artifacts.configToml
  assert equal $config.default_model "work-claude"
  assert equal $config.theme "acme"
  assert equal $config.statusline {
    enabled: true
    show_cost: true
    style: "minimal"
  }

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
  assert ("api_key" not-in $anthropic)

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
  assert ("api_key" not-in $google)

  assert equal $config.models.work-claude {
    provider: "my-gateway-anthropic"
    model: "gw/claude-opus-5-5"
    max_output_tokens: 128000
    reasoning_effort: "medium"
  }
  assert equal $config.models."work-claude/flagship" {
    provider: "my-gateway-anthropic"
    model: "gw/claude-opus-5-5"
    max_output_tokens: 128000
    reasoning_effort: "high"
  }
  assert equal $config.models."work-claude/prose" {
    provider: "my-gateway-google"
    model: "google/gemini-4-neon"
    max_output_tokens: 65536
    reasoning_effort: "high"
  }
  assert equal $config.profiles.work-claude "work-claude"

  # ------------------------------------------------------------------------------------------------
  # models.toml
  # ------------------------------------------------------------------------------------------------
  let models = (open $artifacts.modelsToml).models
  let model_keys = $models | each {|entry| $"($entry.provider_wire):($entry.id)" }
  assert equal ($model_keys | length) ($model_keys | uniq | length)

  for entry in $models {
    let unknown = $entry | columns | where {|col| $col not-in $ALLOWED_MODEL_COLUMNS }
    assert equal $unknown [] $"unexpected fields in models.toml entry ($entry.id): ($unknown)"
  }

  let opus = $models | where id == "gw/claude-opus-5-5" | first
  assert equal $opus {
    id: "gw/claude-opus-5-5"
    name: "Claude Opus 5.5"
    provider_wire: "anthropic"
    context_window: 1000000
    max_output_tokens: 128000
    supports_reasoning: true
    supported_efforts: ["low" "medium" "high" "xhigh" "max"]
    input_modalities: ["text" "image"]
  }

  let gemini = $models | where id == "google/gemini-4-neon" | first
  assert equal $gemini {
    id: "google/gemini-4-neon"
    name: "Gemini 4 Neon"
    provider_wire: "openai"
    context_window: 1048576
    max_output_tokens: 65536
    supports_reasoning: true
    supported_efforts: ["low" "medium" "high"]
    input_modalities: ["text" "image"]
  }

  # ------------------------------------------------------------------------------------------------
  # mcp.toml
  # ------------------------------------------------------------------------------------------------
  let mcp = open $artifacts.mcpToml
  assert equal $mcp.defer_tools true
  assert ($mcp.servers.Local.command | str ends-with "/bin/local-mcp")
  assert equal $mcp.servers.Local {
    command: $artifacts.localMcpCommand
    timeout_ms: 120000
  }
  assert equal $mcp.servers.Remote {
    url: "https://mcp.example.test/mcp"
    timeout_ms: 120000
  }
  assert ("Excluded" not-in $mcp.servers)

  # ------------------------------------------------------------------------------------------------
  # Multi-CA config.toml
  # ------------------------------------------------------------------------------------------------
  let multi_ca = open $artifacts.multiCaConfigToml
  assert equal $multi_ca.providers.prof-a.extra_ca_certs ["/run/secrets/ca-a.pem"]
  assert equal $multi_ca.providers.prof-b.extra_ca_certs ["/run/secrets/ca-b.pem"]
}
