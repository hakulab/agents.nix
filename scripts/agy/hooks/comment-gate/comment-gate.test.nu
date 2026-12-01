#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Comment-Gate Hook Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "comment-gate.nu")

def "test agy comment-gate maps pass, reject, and error to PreToolUse decisions" [] {
  let dir = (mktemp --directory)
  let config_file = ($dir | path join "config.json")

  {commentGateCheck: ($env.NU_TEST_STUBS | path join "comment-gate-check")}
  | to json
  | save $config_file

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
      $payload | to json | run-script $SCRIPT --config $config_file
    }
    assert equal $run.exit_code 0 $run.stderr
    assert equal ($run.stdout | from json | get decision) $case.decision ($case | to nuon)
  }
}
