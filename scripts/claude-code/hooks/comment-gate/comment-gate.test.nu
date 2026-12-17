#!/usr/bin/env nu

# ==================================================================================================
# Claude Code Comment-Gate Hook Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "comment-gate.nu")

def run-gate [
  payload: record
  env_vars: record
]: nothing -> any {
  let dir = (mktemp -d)
  let config_file = ($dir | path join "config.json")

  {commentGateCheck: ($env.NU_TEST_STUBS | path join "comment-gate-check")}
  | to json
  | save $config_file

  let run = with-env $env_vars {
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

def "test Write and Edit payloads are forwarded to the checker" [] {
  let cases = [
    {
      name: "Write"
      payload: {
        tool_name: "Write"
        tool_input: {
          file_path: "/repo/load.py"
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
      name: "Edit"
      payload: {
        tool_name: "Edit"
        tool_input: {
          file_path: "/repo/load.py"
          old_string: "pass"
          new_string: "# bad comment\npass"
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
    let dir = (mktemp -d)
    let edits_log = ($dir | path join "edits.json")

    let context = (
      run-gate $case.payload {
        STUB_LOG: $edits_log
        STUB_RESULT: ({status: "reject", message: "flagged"} | to json --raw)
      }
    )

    assert equal (open $edits_log) $case.expected_edits $case.name
    assert equal $context "flagged" $case.name
  }
}

def "test pass, reject, and error results map to hook output" [] {
  let payload = {
    tool_name: "Write"
    tool_input: {
      file_path: "/repo/load.py"
      content: "# bad comment\npass\n"
    }
  }

  let pass_context = (
    run-gate $payload {STUB_RESULT: ({status: "pass"} | to json --raw)}
  )
  assert equal $pass_context null

  let error_context = (
    run-gate $payload {
      STUB_RESULT: ({
        status: "error"
        problem: "no verdict"
        message: "unchecked: no verdict"
      } | to json --raw)
    }
  )
  assert equal $error_context "unchecked: no verdict"

  let crash_context = (
    run-gate $payload {STUB_ERROR: "checker crashed"}
  )
  assert equal $crash_context (
    "
    The comment gate could not check the text you just wrote, so its comments went unreviewed.
    Reason: checker crashed
    "
    | str dedent
  )
}

def "test failed tool calls stay silent without calling the checker" [] {
  let dir = (mktemp -d)
  let edits_log = ($dir | path join "edits.json")
  let payload = {
    tool_name: "Write"
    tool_is_error: true
    tool_input: {
      file_path: "/repo/load.py"
      content: "# bad comment\npass\n"
    }
  }

  let context = (
    run-gate $payload {
      STUB_LOG: $edits_log
      STUB_RESULT: ({status: "reject", message: "flagged"} | to json --raw)
    }
  )

  assert equal $context null
  assert (not ($edits_log | path exists))
}
