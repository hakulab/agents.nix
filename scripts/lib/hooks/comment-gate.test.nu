#!/usr/bin/env nu

# ==================================================================================================
# PostToolUse Comment-Gate Library Tests
# ==================================================================================================

use std/assert
use std-rfc/str

const SCRIPT_DIR = path self "."

def run-gate [
  payload: any
  env_vars: record
]: nothing -> record {
  let config = {
    commentGateCheck: ($env.NU_TEST_STUBS | path join "comment-gate-check")
  }
  let body = if ($payload | describe) == "string" {
    $payload
  } else {
    $payload | to json
  }
  let snippet = 'use comment-gate.nu [run-post-tool-use]; run-post-tool-use ($env.TEST_CONFIG | from json) {|input, config| $input.edits }'
  let full_env = (
    $env_vars
    | merge {TEST_CONFIG: ($config | to json --raw)}
  )

  let run = with-env $full_env {
    $body
    | (
      ^$nu.current-exe
        --no-config-file
        -I $SCRIPT_DIR
        -c $snippet
      | complete
    )
  }
  assert equal $run.exit_code 0 $run.stderr
  $run
}

def "test pass stays silent after forwarding extracted edits" [] {
  let dir = (mktemp -d)
  let edits_log = ($dir | path join "edits.json")
  let edits = [
    {
      path: "/repo/load.py"
      text: "pass\n"
    }
  ]

  let run = (
    run-gate {edits: $edits} {
      STUB_LOG: $edits_log
      STUB_RESULT: ({status: "pass"} | to json --raw)
    }
  )

  assert equal (open $edits_log) $edits
  assert equal [$run.stdout $run.stderr] ["" ""]
}

def "test reject emits PostToolUse additionalContext" [] {
  let payload = {
    edits: [
      {
        path: "/repo/load.py"
        text: "# bad comment\npass\n"
      }
    ]
  }

  let run = (
    run-gate $payload {
      STUB_RESULT: ({status: "reject", message: "flagged"} | to json --raw)
    }
  )

  assert equal ($run.stdout | from json) {
    hookSpecificOutput: {
      hookEventName: "PostToolUse"
      additionalContext: "flagged"
    }
  }
  assert equal $run.stderr ""
}

def "test error verdict and nonzero checker exit emit unchecked context and stderr" [] {
  let payload = {
    edits: [
      {
        path: "/repo/load.py"
        text: "# bad comment\npass\n"
      }
    ]
  }
  let cases = [
    {
      name: "error verdict"
      env_vars: {
        STUB_RESULT: ({
          status: "error"
          problem: "no verdict"
          message: "unchecked: no verdict"
        } | to json --raw)
      }
      expected_context: "unchecked: no verdict"
      expected_stderr: "comment-gate: no verdict\n"
    }
    {
      name: "nonzero checker exit"
      env_vars: {STUB_ERROR: "checker crashed"}
      expected_context: (
        "
        The comment gate could not check the text you just wrote, so its comments went unreviewed.
        Reason: checker crashed
        "
        | str dedent
      )
      expected_stderr: "comment-gate: checker crashed\n"
    }
  ]

  for case in $cases {
    let run = (run-gate $payload $case.env_vars)

    assert equal ($run.stdout | from json) {
      hookSpecificOutput: {
        hookEventName: "PostToolUse"
        additionalContext: $case.expected_context
      }
    } $case.name
    assert equal $run.stderr $case.expected_stderr $case.name
  }
}

def "test failed tool calls and empty edits stay silent without calling checker" [] {
  let cases = [
    {
      name: "tool_is_error"
      payload: {
        tool_is_error: true
        edits: [
          {
            path: "/repo/load.py"
            text: "# bad comment\npass\n"
          }
        ]
      }
    }
    {
      name: "empty edits"
      payload: {edits: []}
    }
  ]

  for case in $cases {
    let dir = (mktemp -d)
    let edits_log = ($dir | path join "edits.json")

    let run = (
      run-gate $case.payload {
        STUB_LOG: $edits_log
        STUB_RESULT: ({status: "reject", message: "flagged"} | to json --raw)
      }
    )

    assert equal [$run.stdout $run.stderr] ["" ""] $case.name
    assert (not ($edits_log | path exists)) $case.name
  }
}

def "test invalid JSON stdin emits unchecked context and stderr" [] {
  let dir = (mktemp -d)
  let edits_log = ($dir | path join "edits.json")
  let prefix = (
    "
    The comment gate could not check the text you just wrote, so its comments went unreviewed.
    Reason:
    "
    | str dedent
  )

  let run = (
    run-gate "{invalid" {
      STUB_LOG: $edits_log
      STUB_RESULT: ({status: "reject", message: "flagged"} | to json --raw)
    }
  )

  let output = ($run.stdout | from json)
  assert equal $output.hookSpecificOutput.hookEventName "PostToolUse"
  assert ($output.hookSpecificOutput.additionalContext | str starts-with $prefix)
  assert ($run.stderr | str starts-with "comment-gate: ")
  assert (not ($edits_log | path exists))
}
