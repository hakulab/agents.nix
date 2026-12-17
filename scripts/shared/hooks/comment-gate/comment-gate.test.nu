#!/usr/bin/env nu

# ==================================================================================================
# Comment Gate Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "comment-gate.nu")
const CHECK_SCRIPT = ($SCRIPT_DIR | path join "check.nu")

# The context the hook hands the agent, or null when it stays silent.
def gate [
  env_vars: record
  --payload: any = null
  --edits-log: string = ""
]: nothing -> any {
  let dir = (mktemp --directory)
  let check_config = ($dir | path join "check-config.json")
  let config_file = ($dir | path join "config.json")
  let checker = ($dir | path join "comment-gate-check")

  let model_call = ($env.NU_TEST_STUBS | path join "model-call")
  {
    modelCall: $model_call
    model: "stub"
    prompt: ""
  }
  | to json
  | save $check_config

  let log_step = if ($edits_log | is-not-empty) {
    $"tee '($edits_log)' | "
  } else {
    ""
  }
  (
    $"
    #!/bin/sh
    ($log_step)exec '($nu.current-exe)' --no-config-file '($CHECK_SCRIPT)' --config '($check_config)'
    "
    | str dedent
  )
  | save $checker
  ^chmod +x $checker

  {
    commentGateCheck: $checker
    patchInput: ""
  }
  | to json
  | save $config_file

  let event_payload = if $payload != null {
    $payload
  } else {
    {
      tool_name: "Write"
      tool_input: {
        file_path: "/repo/load.py"
        content: (
          "
          def load(path):
              # Open the file and read it
              return open(path).read()
          "
          | str dedent
        )
      }
    }
  }

  let run = with-env $env_vars {
    $event_payload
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

def "test a passing verdict stays silent" [] {
  let context = (gate {STUB_REPLY: "ok: true"})

  assert equal $context null
}

def "test a failing verdict hands the findings to the agent" [] {
  let reply = (
    "
    - Quote: `# Open the file and read it`

    ok: false
    "
    | str dedent
  )

  let context = (gate {STUB_REPLY: $reply})

  assert equal $context (
    "
    The comment gate flagged comments in the text you just wrote.
    Check each finding against surrounding code and comparable files before changing it.
    Change only the flagged spans.

    - Quote: `# Open the file and read it`
    ok: false
    "
    | str dedent
  )
}

def "test a call without a verdict tells the agent why the text went unchecked" [] {
  let timeout = "model-call: curl: (28) Connection timed out"
  let cases = [
    [env_vars reason];
    [{STUB_ERROR: $timeout} $timeout]
    [{STUB_REPLY: "The comment looks fine."} "the model's reply carries no verdict"]
  ]

  for case in $cases {
    let context = (gate $case.env_vars)

    assert equal $context (
      $"
      The comment gate could not check the text you just wrote, so its comments went unreviewed.
      Reason: ($case.reason)
      "
      | str dedent
    ) ($case.env_vars | to nuon)
  }
}

def "test ox-plugin-tools write and edit payloads are forwarded to the checker" [] {
  let reply = (
    "
    - Quote: `# Open the file and read it`

    ok: false
    "
    | str dedent
  )
  let expected_context = (
    "
    The comment gate flagged comments in the text you just wrote.
    Check each finding against surrounding code and comparable files before changing it.
    Change only the flagged spans.

    - Quote: `# Open the file and read it`
    ok: false
    "
    | str dedent
  )
  let write_content = (
    "
    def load(path):
        # Open the file and read it
        return open(path).read()
    "
    | str dedent
  )
  let cases = [
    {
      name: "write"
      payload: {
        tool_name: "write"
        tool_input: {
          path: "/repo/load.py"
          content: $write_content
        }
      }
      expected_edits: [
        {
          path: "/repo/load.py"
          text: $write_content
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
              old_text: "return open(path).read()"
              new_text: "# Open the file and read it\nreturn open(path).read()"
            }
            {
              old_text: "pass"
              new_text: "return None"
            }
          ]
        }
      }
      expected_edits: [
        {
          path: "/repo/load.py"
          before: "return open(path).read()"
          text: "# Open the file and read it\nreturn open(path).read()"
        }
        {
          path: "/repo/load.py"
          before: "pass"
          text: "return None"
        }
      ]
    }
  ]

  for case in $cases {
    let dir = (mktemp --directory)
    let edits_log = ($dir | path join "edits.json")

    let context = (
      gate {STUB_REPLY: $reply}
        --payload $case.payload
        --edits-log $edits_log
    )

    assert equal (open $edits_log) $case.expected_edits $case.name
    assert equal $context $expected_context $case.name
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
      content: (
        "
        def load(path):
            # Open the file and read it
            return open(path).read()
        "
        | str dedent
      )
    }
  }

  let context = (
    gate {STUB_REPLY: "- Quote: `# Open the file and read it`\n\nok: false"}
      --payload $payload
      --edits-log $edits_log
  )

  assert equal $context null
  assert (not ($edits_log | path exists))
}
