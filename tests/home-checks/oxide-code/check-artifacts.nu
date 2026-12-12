# ==================================================================================================
# Oxide Code Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify generated config.toml, models.toml, mcp.toml, and multi-CA config.toml artifacts.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  # ------------------------------------------------------------------------------------------------
  # config.toml
  # ------------------------------------------------------------------------------------------------
  let config = open $artifacts.configToml
  assert equal $config.default_model "work-claude"
  assert equal $config.statusline { enabled: true }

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

  assert equal $config.models.work-claude {
    provider: "my-gateway-anthropic"
    model: "gw/primary"
    max_output_tokens: 128000
    reasoning_effort: "medium"
  }
  assert equal $config.models."work-claude/flagship" {
    provider: "my-gateway-anthropic"
    model: "gw/primary"
    max_output_tokens: 128000
    reasoning_effort: "high"
  }
  assert equal $config.models."work-claude/prose" {
    provider: "my-gateway-google"
    model: "alt/writer"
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

  let opus = $models | where id == "gw/primary" | first
  assert equal $opus {
    id: "gw/primary"
    name: "Claude Opus 5.5"
    provider_wire: "anthropic"
    context_window: 1000000
    max_output_tokens: 128000
    supports_reasoning: true
    supported_efforts: ["low" "medium" "high" "xhigh" "max"]
    input_modalities: ["text" "image"]
  }

  let gemini = $models | where id == "alt/writer" | first
  assert equal $gemini {
    id: "alt/writer"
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
