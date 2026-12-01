#!/usr/bin/env nu

# ==================================================================================================
# Completeness Gate Core Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "check.nu")

def "test completeness core forwards modelCall request, parses verdicts, and reports errors" [] {
  let dir = (mktemp --directory)
  let log = ($dir | path join "request.jsonl")
  let config_file = ($dir | path join "config.json")

  {
    modelCall: ($env.NU_TEST_STUBS | path join "model-call")
    model: "test-model"
    prompt: "Check completeness."
  }
  | to json
  | save $config_file

  let payload = (
    {
      lastUserInput: "Update the module and run tests."
      finalModelOutput: "I updated the module and can run tests if you want."
    }
    | to json
  )

  let ok_reply = ({ok: true, reason: "all done"} | to json --raw)
  let ok_run = with-env {STUB_LOG: $log, STUB_REPLY: $ok_reply} {
    $payload | run-script $SCRIPT --config $config_file
  }
  assert equal $ok_run.exit_code 0 $ok_run.stderr
  assert equal ($ok_run.stdout | from json) {status: "pass"}
  assert equal (open $log | from json) {
    model: "test-model"
    maxTokens: 8192
    json: true
    system: "Check completeness."
    user: $payload
  }

  let fenced_reply = (
    "
    ```json
    {\"ok\": false, \"reason\": \"Run the test suite before stopping.\"}
    ```
    "
    | str dedent
  )
  let reject_expected = {
    status: "reject"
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
  let pass = {status: "pass"}
  let cases = [
    [env_vars status expected_field];
    [{STUB_REPLY: $fenced_reply} "reject" $reject_expected]
    [{STUB_REPLY: $impossible_reply} "pass" $pass]
    [{STUB_ERROR: "gateway timeout"} "error" "gateway timeout"]
    [{STUB_REPLY: "not json at all"} "error" ""]
    [{STUB_REPLY: "[1, 2]"} "error" "not a JSON object"]
    [{STUB_REPLY: ({reason: "missing ok"} | to json --raw)} "error" "missing boolean ok"]
    [{STUB_REPLY: ({ok: "false", reason: "string ok"} | to json --raw)} "error" "missing boolean ok"]
    [{STUB_REPLY: ({ok: false} | to json --raw)} "error" "missing reason"]
    [{STUB_REPLY: ({ok: false, reason: "   "} | to json --raw)} "error" "missing reason"]
    [{STUB_REPLY: ({ok: false, reason: ["a"]} | to json --raw)} "error" "missing reason"]
    [{STUB_REPLY: ({ok: false, reason: {msg: "a"}} | to json --raw)} "error" "missing reason"]
    [{STUB_REPLY: ({ok: false, reason: 42} | to json --raw)} "error" "missing reason"]
    [{STUB_REPLY: ({ok: false, reason: true} | to json --raw)} "error" "missing reason"]
  ]

  for case in $cases {
    let run = with-env $case.env_vars {
      $payload | run-script $SCRIPT --config $config_file
    }
    let label = ($case.env_vars | to nuon)
    assert equal $run.exit_code 0 $label
    let res = ($run.stdout | from json)
    if $case.status == "error" {
      assert equal $res.status "error" $label
      assert ($res.problem | str trim | is-not-empty) $label
      if ($case.expected_field | is-not-empty) {
        assert ($res.problem | str contains $case.expected_field) $"($label): ($res.problem)"
      }
    } else {
      assert equal $res $case.expected_field $label
    }
  }
}
