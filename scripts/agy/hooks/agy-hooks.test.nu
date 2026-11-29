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
