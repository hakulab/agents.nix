# ==================================================================================================
# Shared Module Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify the generated CuaDriver MCP wrapper scripts for default and custom executables.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  let default_wrapper = open --raw $artifacts.cuaDefaultWrapper
  assert ($default_wrapper | str contains 'export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"')
  assert ($default_wrapper | str contains 'exec cua-driver mcp "$@"')

  let custom_wrapper = open --raw $artifacts.cuaCustomWrapper
  assert ($custom_wrapper | str contains 'export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"')
  assert ($custom_wrapper | str contains 'exec /opt/custom/cua-driver mcp "$@"')
}
