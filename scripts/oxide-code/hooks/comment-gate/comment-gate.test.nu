#!/usr/bin/env nu

# ==================================================================================================
# Oxide Code Comment-Gate Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "comment-gate.nu")

def run-gate [
  payload: record
  result: record
  --edits-log: string = ""
]: nothing -> any {
  let dir = (mktemp --directory)
  let config_file = ($dir | path join "config.json")

  {commentGateCheck: ($env.NU_TEST_STUBS | path join "comment-gate-check")}
  | to json
  | save $config_file

  let run = with-env {
    STUB_LOG: $edits_log
    STUB_RESULT: ($result | to json --raw)
  } {
    $payload
    | to json
    | run-script $SCRIPT --config $config_file
  }
  assert equal $run.exit_code 0 $run.stderr

  if ($run.stdout | str trim | is-empty) {
    null
  } else {
    $run.stdout | from json | get hookSpecificOutput.additionalContext
  }
}

def "test write and edit payloads are forwarded to the checker" [] {
  let cases = [
    {
      name: "write"
      payload: {
        tool_name: "write"
        tool_input: {
          path: "/repo/load.py"
          content: "# bad comment\npass\n"
        }
      }
      expected_edits: [
        {
          path: "/repo/load.py"
          text: "# bad comment\npass\n"
        }
      ]
    }
    {
      name: "edit"
      payload: {
        tool_name: "edit"
        tool_input: {
          path: "/repo/load.py"
          edits: [
            {
              old_text: "pass"
              new_text: "# bad comment\npass"
            }
          ]
        }
      }
      expected_edits: [
        {
          path: "/repo/load.py"
          before: "pass"
          text: "# bad comment\npass"
        }
      ]
    }
  ]

  for case in $cases {
    let dir = (mktemp --directory)
    let edits_log = ($dir | path join "edits.json")

    let context = (
      run-gate $case.payload {status: "reject", message: "flagged"}
        --edits-log $edits_log
    )

    assert equal (open $edits_log) $case.expected_edits $case.name
    assert equal $context "flagged" $case.name
  }
}

def "test failed tool calls stay silent without calling the checker" [] {
  let dir = (mktemp --directory)
  let edits_log = ($dir | path join "edits.json")
  let payload = {
    tool_name: "write"
    tool_is_error: true
    tool_input: {
      path: "/repo/load.py"
      content: "# bad comment\npass\n"
    }
  }

  let context = (
    run-gate $payload {status: "reject", message: "flagged"}
      --edits-log $edits_log
  )

  assert equal $context null
  assert (not ($edits_log | path exists))
}
