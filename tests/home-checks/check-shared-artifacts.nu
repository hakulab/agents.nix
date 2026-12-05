# ==================================================================================================
# Shared Module Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify the generated CuaDriver MCP wrapper script.
def main [] {
  let artifacts = $env.ARTIFACTS | from json
  let wrapper = open --raw $artifacts.cuaWrapper

  assert ($wrapper | str contains 'export PATH="${PATH:+$PATH:}/opt/homebrew/bin:/usr/local/bin"')
  assert ($wrapper | str contains 'exec cua-driver mcp "$@"')
}
