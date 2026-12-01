#!/usr/bin/env nu

# ==================================================================================================
# Comment-Gate Check Stub
# ==================================================================================================
# Stands in for the comment-gate checker in the Antigravity CLI hook tests, printing `STUB_RESULT`.
# ==================================================================================================

def main [] {
  ^cat | ignore
  print $env.STUB_RESULT
}
