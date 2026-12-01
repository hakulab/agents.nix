#!/usr/bin/env nu

# ==================================================================================================
# Model Call Stub
# ==================================================================================================
# Stands in for the model caller in the completeness core tests.
# ==================================================================================================

def main [] {
  let raw = (^cat)
  let log = ($env | get -o STUB_LOG | default "")
  if ($log | is-not-empty) {
    $raw | from json | to json --raw | $"($in)\n" | save --append $log
  }

  let error = ($env | get -o STUB_ERROR | default "")
  if ($error | is-not-empty) {
    print --stderr $error
    exit 1
  }
  print --no-newline ($env | get -o STUB_REPLY | default "")
}
