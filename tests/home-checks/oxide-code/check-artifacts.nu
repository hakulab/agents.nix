# ==================================================================================================
# oxide-code Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify env scrubbing, profile loading, and missing-key failure on the wrapped ox binary.
def main [] {
  let artifacts = $env.ARTIFACTS | from json

  $env.ANTHROPIC_AUTH_TOKEN = "stale-token"
  $env.ANTHROPIC_BASE_URL = "https://stale.example.test"
  $env.OX_EXTRA_CA_CERTS = "/stale/ca.pem"

  let official = ^$artifacts.officialWrapper --version | complete
  assert equal $official.exit_code 0 $official.stderr
  assert equal ($official.stdout | split row "\n") [
    ""
    ""
    ""
    "--version"
    ""
  ]

  let gw = ^$artifacts.gwWrapper --version | complete
  assert equal $gw.exit_code 0 $gw.stderr
  assert equal ($gw.stdout | split row "\n") [
    "fixture-key"
    "https://gw.example.test/anthropic"
    ""
    "--version"
    ""
  ]

  let missing = ^$artifacts.missingKeyWrapper --version | complete
  assert equal $missing.exit_code 1
  assert ($missing.stderr | str contains "/fixtures/missing-ox-key")
  assert equal $missing.stdout ""
}
