#!/usr/bin/env nu

# ==================================================================================================
# Comment-Gate Check Stub
# ==================================================================================================
# Stands in for the comment-gate checker in the Oxide Code hook tests.
# ==================================================================================================

def main [] {
  let input = (^cat)
  let log = ($env | get -o STUB_LOG | default "")
  if ($log | is-not-empty) {
    $input | save --force $log
  }
  print $env.STUB_RESULT
}
