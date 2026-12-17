#!/usr/bin/env nu

# ==================================================================================================
# PostToolUse Auto-Format Library Tests
# ==================================================================================================

use std/assert

const SCRIPT_DIR = path self "."

def run-format [
  payload: any
  --report: string = ""
  --exit-code: int = 0
  --stderr: string = ""
]: nothing -> record {
  let dir = (mktemp -d)
  let log = ($dir | path join "calls.jsonl")
  let config = {
    fileFormatter: ($env.NU_TEST_STUBS | path join "file-formatter")
  }
  let body = if ($payload | describe) == "string" {
    $payload
  } else {
    $payload | to json
  }
  let snippet = 'use auto-format.nu [run-post-tool-use]; run-post-tool-use ($env.TEST_CONFIG | from json) {|input, config| $input.paths }'

  let run = with-env {
    STUB_LOG: $log
    STUB_OUTPUT: $report
    STUB_EXIT: $exit_code
    STUB_STDERR: $stderr
    TEST_CONFIG: ($config | to json --raw)
  } {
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

  {
    calls: (if ($log | path exists) {
      open $log | from json --objects
    } else {
      []
    })
    run: $run
  }
}

def "test expands extracted paths in event cwd and invokes formatter" [] {
  let cwd = (mktemp -d | path expand)
  let payload = {
    cwd: $cwd
    paths: ["notes.md" "./sub/doc.md"]
  }

  let result = (run-format $payload)

  assert equal $result.calls [
    {
      cwd: $cwd
      args: [
        ($cwd | path join "notes.md" | path expand)
        ($cwd | path join "sub/doc.md" | path expand)
      ]
    }
  ]
  assert equal [$result.run.stdout $result.run.stderr] ["" ""]
}

def "test forwards formatter stdout as additionalContext and stderr to stderr" [] {
  let cwd = (mktemp -d | path expand)
  let payload = {
    cwd: $cwd
    paths: ["notes.md"]
  }
  let report = "runner text one\n\nrunner text two"

  let result = (
    run-format $payload
      --report $report
      --exit-code 7
      --stderr "formatter warning"
  )

  assert equal $result.calls [
    {
      cwd: $cwd
      args: [($cwd | path join "notes.md" | path expand)]
    }
  ]
  assert equal ($result.run.stdout | from json) {
    hookSpecificOutput: {
      hookEventName: "PostToolUse"
      additionalContext: $report
    }
  }
  assert equal $result.run.stderr "formatter warning\n"
}

def "test tool errors, empty paths, and malformed JSON exit silently without calling formatter" [] {
  let cwd = (mktemp -d | path expand)
  let cases = [
    {
      name: "tool_is_error"
      payload: {
        cwd: $cwd
        tool_is_error: true
        paths: ["notes.md"]
      }
    }
    {
      name: "empty paths"
      payload: {
        cwd: $cwd
        paths: []
      }
    }
    {
      name: "malformed JSON"
      payload: "{invalid"
    }
  ]

  for case in $cases {
    let result = (run-format $case.payload)

    assert equal [$result.run.stdout $result.run.stderr $result.calls] ["" "" []] $case.name
  }
}
