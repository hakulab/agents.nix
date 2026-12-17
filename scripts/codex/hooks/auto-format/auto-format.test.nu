#!/usr/bin/env nu

# ==================================================================================================
# Codex Auto-Format Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "auto-format.nu")
const PATCH_INPUT = ($SCRIPT_DIR | path join "../patch-input/patch-input.nu")

def run-event [
  input: record
  cwd: string
]: nothing -> record {
  let dir = (mktemp -d)
  let bin = ($dir | path join "bin")
  let log = ($dir | path join "calls.jsonl")
  let config_file = ($dir | path join "config.json")
  let parser = ($bin | path join "patch-input")

  mkdir $bin
  ^ln -s (which cat | get 0.path) ($bin | path join "cat")
  open --raw $PATCH_INPUT
  | str replace --regex "^#!.*" $"#!($nu.current-exe) --no-config-file"
  | save $parser
  ^chmod +x $parser
  {
    fileFormatter: ($env.NU_TEST_STUBS | path join "file-formatter")
    patchInput: $parser
  }
  | to json
  | save $config_file

  let payload = (
    $input
    | upsert cwd $cwd
    | to json
  )
  let run = with-env {
    PATH: $bin
    STUB_LOG: $log
    STUB_OUTPUT: ""
    STUB_EXIT: 0
    STUB_STDERR: ""
  } {
    $payload
    | run-script $SCRIPT --config $config_file
  }
  assert equal $run.exit_code 0 $run.stderr

  {
    calls: (if ($log | path exists) {
      open $log | from json --objects
    } else {
      []
    })
    run: $run
  }
}

def "test patch payloads forward non-delete paths from the event cwd" [] {
  let cases = [
    {
      input: {
        tool_name: "apply_patch"
        tool_input: {
          command: ([
            "*** Begin Patch"
            "*** Update File: --notes.md"
            "*** Update File: ./notes.md"
            "*** Add File: added.md"
            "*** Delete File: deleted.md"
            "*** End Patch"
          ] | str join "\n")
        }
      }
      paths: ["--notes.md" "./notes.md" "added.md"]
    }
    {
      input: {
        tool_name: "apply_patch"
        tool_input: {
          command: ([
            "*** Begin Patch"
            "*** Update File: --x;print INJECTED"
            "*** End Patch"
          ] | str join "\n")
        }
      }
      paths: ["--x;print INJECTED"]
    }
    {
      input: {
        tool_name: "apply_patch"
        tool_input: {command: "*** Begin Patch\n*** Delete File: deleted.md\n*** End Patch"}
      }
      paths: []
    }
  ]

  for case in $cases {
    let cwd = (mktemp -d | path expand)

    let result = (run-event $case.input $cwd)

    let expected = if ($case.paths | is-empty) {
      []
    } else {
      [
        {
          cwd: $cwd
          args: ($case.paths | each {|path| $cwd | path join $path | path expand })
        }
      ]
    }
    assert equal $result.calls $expected ($case | to nuon)
    assert equal $result.run.stdout ""
  }
}
