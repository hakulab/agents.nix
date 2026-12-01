#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Hook Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const AUTO_FORMAT = ($SCRIPT_DIR | path join "auto-format.nu")
const COMMENT_GATE = ($SCRIPT_DIR | path join "comment-gate.nu")
const COMPLETENESS = ($SCRIPT_DIR | path join "completeness.nu")

def "test agy auto-format forwards Path and skips failed tool calls" [] {
  let cwd = (mktemp --directory | path expand)
  let dir = (mktemp --directory)
  let log = ($dir | path join "calls.txt")
  let stub = ($dir | path join "file-formatter")
  let config_file = ($dir | path join "config.json")

  (
    r#'
    #!/bin/sh
    printf '%s\n' "$@" >> "$STUB_LOG"
    '#
    | str dedent
  )
  | save $stub
  ^chmod +x $stub
  {fileFormatter: $stub} | to json | save $config_file

  let ok_run = with-env {STUB_LOG: $log} {
    {
      cwd: $cwd
      toolCall: {name: "write_file", args: {Path: "notes.md"}}
    }
    | to json
    | run-script $AUTO_FORMAT --config $config_file
  }
  assert equal $ok_run.exit_code 0 $ok_run.stderr
  assert equal ($ok_run.stdout | from json) {}
  assert equal (open $log | str trim) ($cwd | path join "notes.md")

  rm $log
  let err_run = with-env {STUB_LOG: $log} {
    {
      cwd: $cwd
      error: "permission denied"
      toolCall: {name: "write_file", args: {Path: "notes.md"}}
    }
    | to json
    | run-script $AUTO_FORMAT --config $config_file
  }
  assert equal $err_run.exit_code 0 $err_run.stderr
  assert equal ($err_run.stdout | from json) {}
  assert (not ($log | path exists))
}

def "test agy comment-gate maps pass, reject, and error to PreToolUse decisions" [] {
  let dir = (mktemp --directory)
  let checker = ($dir | path join "comment-gate-check")
  let config_file = ($dir | path join "config.json")

  (
    r#'
    #!/bin/sh
    printf '%s\n' "$STUB_RESULT"
    '#
    | str dedent
  )
  | save $checker
  ^chmod +x $checker
  {commentGateCheck: $checker} | to json | save $config_file

  let payload = {
    hookEventName: "PreToolUse"
    toolCall: {
      name: "write_file"
      args: {
        Path: "/repo/load.py"
        Content: (
          "
          def load():
              # comment
              return 1
          "
          | str dedent
        )
      }
    }
  }

  for case in [
    {result: {status: "pass"}, decision: "allow"}
    {result: {status: "reject", message: "flagged"}, decision: "deny"}
    {result: {status: "error", problem: "timeout", message: "unreviewed"}, decision: "allow"}
  ] {
    let run = with-env {STUB_RESULT: ($case.result | to json --raw)} {
      $payload | to json | run-script $COMMENT_GATE --config $config_file
    }
    assert equal $run.exit_code 0 $run.stderr
    assert equal ($run.stdout | from json | get decision) $case.decision ($case | to nuon)
  }
}

def "test agy completeness fast-paths without calling modelCall" [] {
  let dir = (mktemp --directory)
  let log = ($dir | path join "called.txt")
  let caller = ($dir | path join "model-call")
  let config_file = ($dir | path join "config.json")

  (
    r#'
    #!/bin/sh
    echo called >> "$STUB_LOG"
    printf '{"ok":false,"reason":"should not run"}\n'
    '#
    | str dedent
  )
  | save $caller
  ^chmod +x $caller
  {
    modelCall: $caller
    model: "test-model"
    prompt: "Check completeness."
  }
  | to json
  | save $config_file

  let cases = [
    {
      terminationReason: "USER_CANCELED"
      fullyIdle: true
      continuationActive: false
      finalModelOutput: "Partial reply"
    }
    {
      terminationReason: "ERROR"
      fullyIdle: true
      continuationActive: false
      finalModelOutput: "Partial reply"
    }
    {
      error: "network failure"
      terminationReason: "NO_TOOL_CALL"
      fullyIdle: true
      continuationActive: false
      finalModelOutput: "Partial reply"
    }
    {
      terminationReason: "NO_TOOL_CALL"
      fullyIdle: false
      continuationActive: false
      finalModelOutput: "Still working"
    }
  ]

  for payload in $cases {
    let run = with-env {STUB_LOG: $log} {
      $payload | to json | run-script $COMPLETENESS --config $config_file
    }
    assert equal $run.exit_code 0 $run.stderr
    assert equal ($run.stdout | from json) {decision: "stop"} ($payload | to nuon)
    assert (not ($log | path exists)) ($payload | to nuon)
  }
}

def "test agy completeness maps model verdicts and fails open on errors" [] {
  let dir = (mktemp --directory)
  let caller = ($dir | path join "model-call")
  let config_file = ($dir | path join "config.json")

  (
    r#'
    #!/bin/sh
    cat >/dev/null
    if [ -n "${STUB_ERROR:-}" ]; then
      printf '%s\n' "$STUB_ERROR" >&2
      exit 1
    fi
    printf '%s\n' "$STUB_REPLY"
    '#
    | str dedent
  )
  | save $caller
  ^chmod +x $caller
  {
    modelCall: $caller
    model: "test-model"
    prompt: "Check completeness."
  }
  | to json
  | save $config_file

  let payload = {
    terminationReason: "NO_TOOL_CALL"
    fullyIdle: true
    continuationActive: false
    executionNum: 1
    finalModelOutput: "I updated the module and can run tests if you want."
  }

  let ok_reply = (
    {
      ok: true
      reason: "all done"
    }
    | to json --raw
  )
  let ok_run = with-env {STUB_REPLY: $ok_reply} {
    $payload | to json | run-script $COMPLETENESS --config $config_file
  }
  assert equal $ok_run.exit_code 0 $ok_run.stderr
  assert equal ($ok_run.stdout | from json) {decision: "stop"}

  let fenced_reply = (
    "
    ```json
    {\"ok\": false, \"reason\": \"Run the test suite before stopping.\"}
    ```
    "
    | str dedent
  )
  let block_run = with-env {STUB_REPLY: $fenced_reply} {
    $payload | to json | run-script $COMPLETENESS --config $config_file
  }
  assert equal $block_run.exit_code 0 $block_run.stderr
  assert equal ($block_run.stdout | from json) {
    decision: "continue"
    reason: "Run the test suite before stopping."
  }

  let impossible_reply = (
    {
      ok: false
      impossible: true
      reason: "No cluster access."
    }
    | to json --raw
  )
  let impossible_run = with-env {STUB_REPLY: $impossible_reply} {
    $payload | to json | run-script $COMPLETENESS --config $config_file
  }
  assert equal $impossible_run.exit_code 0 $impossible_run.stderr
  assert equal ($impossible_run.stdout | from json) {decision: "stop"}

  let err_run = with-env {STUB_ERROR: "gateway timeout"} {
    $payload | to json | run-script $COMPLETENESS --config $config_file
  }
  assert equal $err_run.exit_code 0
  assert equal ($err_run.stdout | from json) {decision: "stop"}
  assert ($err_run.stderr | str contains "gateway timeout")

  let bad_json_run = with-env {STUB_REPLY: "not json at all"} {
    $payload | to json | run-script $COMPLETENESS --config $config_file
  }
  assert equal $bad_json_run.exit_code 0
  assert equal ($bad_json_run.stdout | from json) {decision: "stop"}
  assert ($bad_json_run.stderr | str trim | is-not-empty)
}
