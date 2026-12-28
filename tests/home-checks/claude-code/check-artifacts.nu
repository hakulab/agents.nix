# ==================================================================================================
# Claude Code Rendered Artifact Assertions
# ==================================================================================================

use std/assert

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

def parse-agent [path: string]: nothing -> record {
  let matched = (
    open --raw $path
    | parse --regex '(?s)^---\n(?<frontmatter>.*?)\n---\n\n(?<body>.*)$'
  )
  assert equal ($matched | length) 1 $"invalid frontmatter in ($path)"
  let parts = ($matched | first)
  {
    frontmatter: ($parts.frontmatter | from yaml)
    body: ($parts.body | str trim)
  }
}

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

  for expected in [
    {
      name: "architect"
      read_only: true
      skills: ["plan"]
    }
    {
      name: "debugger"
      read_only: false
      skills: ["debug"]
    }
    {
      name: "researcher"
      read_only: true
      skills: []
    }
    {
      name: "reviewer"
      read_only: true
      skills: ["review"]
    }
  ] {
    let agent = parse-agent ($profiles.gateway | path join "agents" $"($expected.name).md")
    let fm = $agent.frontmatter
    assert equal $fm.name $expected.name $"name for ($expected.name)"
    if $expected.read_only {
      assert equal $fm.permissionMode "plan" $"permissionMode for ($expected.name)"
    } else {
      assert ("permissionMode" not-in $fm) $"permissionMode for ($expected.name)"
    }
    if ($expected.skills | is-not-empty) {
      assert equal $fm.skills $expected.skills $"skills for ($expected.name)"
    } else {
      assert ("skills" not-in $fm) $"skills for ($expected.name)"
    }
    assert ($agent.body | is-not-empty) $"body for ($expected.name)"
  }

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

# Verify the generated settings, wrapper, MCP configuration, and profile bundles.
def main [] {
  let artifacts = $env.ARTIFACTS | from json
  check-settings (open $artifacts.settings) $env.HOME_DIRECTORY
  check-wrapper (open --raw $artifacts.wrapper)
  check-profiles $artifacts.profiles
}
