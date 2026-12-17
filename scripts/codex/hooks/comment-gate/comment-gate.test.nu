#!/usr/bin/env nu

# ==================================================================================================
# Codex Comment-Gate Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "comment-gate.nu")

def run-gate [
  payload: record
  env_vars: record
]: nothing -> any {
  let dir = (mktemp -d)
  let config_file = ($dir | path join "config.json")

  {
    commentGateCheck: ($env.NU_TEST_STUBS | path join "comment-gate-check")
    patchInput: ($env.NU_TEST_STUBS | path join "patch-input")
  }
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

def "test patch payloads forward non-delete added lines to the checker" [] {
  let dir = (mktemp -d)
  let edits_log = ($dir | path join "edits.json")
  let patch_files = [
    {
      action: "Add"
      path: "/repo/new.py"
      added: [
        "# added comment"
        "def run():"
        "    pass"
      ]
    }
    {
      action: "Update"
      path: "/repo/load.py"
      added: [
        "# updated comment"
        "return data"
      ]
    }
    {
      action: "Delete"
      path: "/repo/old.py"
      added: []
    }
  ]
  let payload = {
    tool_name: "apply_patch"
    tool_input: {
      command: "*** Begin Patch\n*** End Patch\n"
    }
  }

  let context = (
    run-gate $payload {
      STUB_LOG: $edits_log
      STUB_PATCH_JSON: ($patch_files | to json --raw)
      STUB_RESULT: ({status: "reject", message: "flagged"} | to json --raw)
    }
  )

  assert equal (open $edits_log) [
    {
      path: "/repo/new.py"
      text: "# added comment\ndef run():\n    pass"
    }
    {
      path: "/repo/load.py"
      text: "# updated comment\nreturn data"
    }
  ]
  assert equal $context "flagged"
}

def "test delete-only patches stay silent without calling the checker" [] {
  let dir = (mktemp -d)
  let edits_log = ($dir | path join "edits.json")
  let payload = {
    tool_name: "apply_patch"
    tool_input: {
      command: "*** Begin Patch\n*** Delete File: /repo/old.py\n*** End Patch\n"
    }
  }
  let patch_files = [
    {
      action: "Delete"
      path: "/repo/old.py"
      added: []
    }
  ]

  let context = (
    run-gate $payload {
      STUB_LOG: $edits_log
      STUB_PATCH_JSON: ($patch_files | to json --raw)
      STUB_RESULT: ({status: "reject", message: "flagged"} | to json --raw)
    }
  )

  assert equal $context null
  assert (not ($edits_log | path exists))
}
