# ==================================================================================================
# Claude Code Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# --------------------------------------------------------------------------------------------------
# Settings and hooks
# --------------------------------------------------------------------------------------------------

def has-hook-command [entries: list, fragment: string]: nothing -> bool {
  $entries
  | each {|group| $group.hooks }
  | flatten
  | any {|hook| $hook.command | str contains $fragment }
}

def check-settings [settings: record, home_directory: string] {
  let trusted_script = $"Bash\(($home_directory)/.claude/skills/trusted-skill/scripts/check.sh *\)"
  assert ($trusted_script in $settings.permissions.allow)
  assert ("mcp__CustomHttp__list_items" in $settings.permissions.allow)
  assert ("mcp__CustomHttp__edit_item" not-in $settings.permissions.allow)
  assert (
    $settings.autoMode.environment | any {|entry| $entry | str contains "github.com/example-org" }
  )
  assert equal $settings.enabledPlugins."rust-analyzer-lsp@claude-plugins-official" true
  assert (has-hook-command $settings.hooks.PostToolUse "claude-code-comment-gate")
}

# --------------------------------------------------------------------------------------------------
# Wrapper and MCP
# --------------------------------------------------------------------------------------------------

def referenced-path [text: string, filename: string]: nothing -> string {
  let suffix = $filename | str replace --all "." '\.'
  $text
  | parse --regex ('(?<path>/nix/store/[^\x22\x27\s]+' + $suffix + ')')
  | get 0.path
}

def check-wrapper [wrapper: string] {
  assert ($wrapper | str contains "profile-loader.sh")
  assert ($wrapper | str contains "session-args.sh")

  let session_args = open --raw (referenced-path $wrapper "session-args.sh")
  let mcp = open (referenced-path $session_args "claude-code-mcp-config.json")
  assert ("GitHub" in $mcp.mcpServers)
  assert ("AgentMemory" in $mcp.mcpServers)
  assert equal $mcp.mcpServers.CustomHttp.url "https://mcp.example.test/mcp"
  assert ("DeepWiki" not-in $mcp.mcpServers)
}

# --------------------------------------------------------------------------------------------------
# Profile bundles
# --------------------------------------------------------------------------------------------------

def check-profiles [profiles: record] {
  let gateway_env = open --raw ($profiles.gateway | path join "env.sh")
  assert ($gateway_env | str contains "ANTHROPIC_AUTH_TOKEN")
  assert ($gateway_env | str contains "CUSTOM_PROVIDER_FLAG")
  assert ($gateway_env | str contains "NODE_EXTRA_CA_CERTS")
  assert ($gateway_env | str contains "OVERRIDE_FLAG")
  assert ($gateway_env | str contains "x-tenant: demo")
  assert (not ($gateway_env | str contains "CLAUDE_CODE_AUTO_MODE_SERVER"))

  let alternate_env = open --raw ($profiles.alternate | path join "env.sh")
  assert ($alternate_env | str contains "CLAUDE_CODE_AUTO_MODE_SERVER")
  assert ($alternate_env | str contains "alt/claude-haiku-5-5")

  let oauth_env = open --raw ($profiles.oauth | path join "env.sh")
  assert ($oauth_env | str contains "CLAUDE_CODE_OAUTH_TOKEN")

  let reviewer = $profiles.gateway | path join "agents/reviewer.md"
  assert ("name: reviewer" in (open --raw $reviewer | lines))

  let gateway = open (referenced-path $gateway_env "claude-code-settings-gw-claude.json")
  assert ($gateway.modelSettings.claude-sonnet-5-5.autoCompactWindow > 0)
  assert equal $gateway.modelOverrides.claude-opus-5-5 "gw/claude-opus-5-5"

  let custom_env = open --raw ($profiles.custom | path join "env.sh")
  let custom = open (referenced-path $custom_env "claude-code-settings-custom.json")
  assert equal $custom.permissions.deny ["WebSearch"]

  let identity_env = open --raw ($profiles.identity | path join "env.sh")
  let identity = open (referenced-path $identity_env "claude-code-settings-identity-anthropic.json")
  assert ("modelOverrides" not-in $identity)
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Verify the generated settings, wrapper, MCP configuration, and profile bundles.
def main [] {
  let artifacts = $env.ARTIFACTS | from json
  check-settings (open $artifacts.settings) $env.HOME_DIRECTORY
  check-wrapper (open --raw $artifacts.wrapper)
  check-profiles $artifacts.profiles
}
