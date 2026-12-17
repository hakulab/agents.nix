#!/usr/bin/env nu

# ==================================================================================================
# Comment-Gate Check Stub
# ==================================================================================================

def main [] {
  let input = (^cat)
  let log = ($env | get -o STUB_LOG | default "")
  if ($log | is-not-empty) {
    $input | save --force $log
  }
  let error = ($env | get -o STUB_ERROR | default "")
  if ($error | is-not-empty) {
    print --stderr $error
    exit 1
  }
  print $env.STUB_RESULT
}
