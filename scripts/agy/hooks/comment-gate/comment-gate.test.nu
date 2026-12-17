#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Comment-Gate Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "comment-gate.nu")

def run-gate [
  payload: record
  env_vars: record
]: nothing -> record {
  let dir = (mktemp --directory)
  let config_file = ($dir | path join "config.json")

  {
    commentGateCheck: ($env.NU_TEST_STUBS | path join "comment-gate-check")
  }
  | to json
  | save $config_file

  let run = with-env $env_vars {
    $payload
    | to json
    | run-script $SCRIPT --config $config_file
  }
  assert equal $run.exit_code 0 $run.stderr
  $run.stdout | from json
}

def "test agy comment-gate forwards write-file payloads and denies on rejection" [] {
  let dir = (mktemp --directory)
  let edits_log = ($dir | path join "edits.json")
  let payload = {
    toolCall: {
      name: "write_file"
      args: {
        Path: "/repo/new.py"
        Content: "# new file\ndef run():\n    pass\n"
      }
    }
  }

  let decision = (
    run-gate $payload {
      STUB_LOG: $edits_log
      STUB_RESULT: ({status: "reject", message: "comment rejected"} | to json --raw)
    }
  )

  assert equal (open $edits_log) [
    {
      path: "/repo/new.py"
      text: "# new file\ndef run():\n    pass\n"
    }
  ]
  assert equal $decision {
    decision: "deny"
    reason: "comment rejected"
  }
}

def "test agy comment-gate forwards single-hunk edit-file payloads" [] {
  let dir = (mktemp --directory)
  let edits_log = ($dir | path join "edits.json")
  let payload = {
    toolCall: {
      name: "edit_file"
      args: {
        Path: "/repo/app.py"
        Target: "return 1"
        Replacement: "# return one\nreturn 1"
      }
    }
  }

  let decision = (
    run-gate $payload {
      STUB_LOG: $edits_log
      STUB_RESULT: ({status: "pass"} | to json --raw)
    }
  )

  assert equal (open $edits_log) [
    {
      path: "/repo/app.py"
      before: "return 1"
      text: "# return one\nreturn 1"
    }
  ]
  assert equal $decision {decision: "allow"}
}

def "test agy comment-gate forwards multi-hunk edit-file Edits payloads" [] {
  let dir = (mktemp --directory)
  let edits_log = ($dir | path join "edits.json")
  let payload = {
    toolCall: {
      name: "edit_file"
      args: {
        Path: "/repo/app.py"
        Edits: [
          {
            Target: "x = 1"
            Replacement: "# first\nx = 2"
          }
          {
            Target: "y = 1"
            Replacement: "# second\ny = 2"
          }
        ]
      }
    }
  }

  let decision = (
    run-gate $payload {
      STUB_LOG: $edits_log
      STUB_RESULT: ({status: "pass"} | to json --raw)
    }
  )

  assert equal (open $edits_log) [
    {
      path: "/repo/app.py"
      before: "x = 1"
      text: "# first\nx = 2"
    }
    {
      path: "/repo/app.py"
      before: "y = 1"
      text: "# second\ny = 2"
    }
  ]
  assert equal $decision {decision: "allow"}
}

def "test agy comment-gate allows unrelated tools without calling the checker" [] {
  let dir = (mktemp --directory)
  let edits_log = ($dir | path join "edits.json")
  let payload = {
    toolCall: {
      name: "read_file"
      args: {
        Path: "/repo/app.py"
      }
    }
  }

  let decision = (
    run-gate $payload {
      STUB_LOG: $edits_log
      STUB_RESULT: ({status: "reject", message: "should not run"} | to json --raw)
    }
  )

  assert equal $decision {decision: "allow"}
  assert (not ($edits_log | path exists))
}
