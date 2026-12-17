#!/usr/bin/env nu

# ==================================================================================================
# Oxide Code Workmux PromptWait Hook Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "workmux-prompt-wait.nu")

def run-event [input: any]: nothing -> record {
  let dir = (mktemp --directory)
  let bin = ($dir | path join "bin")
  let log = ($dir | path join "calls.log")
  let workmux = ($bin | path join "workmux")

  mkdir $bin
  ^ln -s (which cat | get 0.path) ($bin | path join "cat")
  (
    $"
    #!/bin/sh
    printf '%s\\n' \"$*\" >> '($log)'
    "
    | str dedent
  )
  | save $workmux
  ^chmod +x $workmux

  let payload = if ($input | describe) == "string" {
    $input
  } else {
    $input | to json
  }
  let run = with-env {PATH: $bin} {
    $payload | run-script $SCRIPT
  }
  assert equal $run.exit_code 0 $run.stderr

  {
    calls: (if ($log | path exists) {
      open --raw $log | lines
    } else {
      []
    })
    run: $run
  }
}

def "test permission confirm sets workmux window status to waiting" [] {
  let result = (run-event {wait_kind: "permission_confirm"})

  assert equal $result.calls ["set-window-status waiting"]
}

def "test idle prompt, missing wait kind, and malformed input do not invoke workmux" [] {
  for input in [
    {wait_kind: "idle_prompt"}
    {}
    "not json"
  ] {
    let result = (run-event $input)

    assert equal $result.calls [] ($input | to nuon)
  }
}
