#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Completeness Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "completeness.nu")

def "test agy completeness fast-paths without calling completenessCheck" [] {
  let dir = (mktemp --directory)
  let log = ($dir | path join "called.jsonl")
  let config_file = ($dir | path join "config.json")

  {completenessCheck: ($env.NU_TEST_STUBS | path join "completeness-check")}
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

  let stub_result = ({status: "reject", reason: "should not run"} | to json --raw)
  for payload in $cases {
    let run = with-env {STUB_LOG: $log, STUB_RESULT: $stub_result} {
      $payload | to json | run-script $SCRIPT --config $config_file
    }
    assert equal $run.exit_code 0 $run.stderr
    assert equal ($run.stdout | from json) {decision: "stop"} ($payload | to nuon)
    assert (not ($log | path exists)) ($payload | to nuon)
  }
}

def "test agy completeness maps checker results to Stop decisions" [] {
  let dir = (mktemp --directory)
  let log = ($dir | path join "payload.jsonl")
  let config_file = ($dir | path join "config.json")

  {completenessCheck: ($env.NU_TEST_STUBS | path join "completeness-check")}
  | to json
  | save $config_file

  let payload = {
    terminationReason: "NO_TOOL_CALL"
    fullyIdle: true
    continuationActive: false
    executionNum: 1
    lastUserInput: "Update the module and run tests."
    finalModelOutput: "I updated the module and can run tests if you want."
  }

  let pass_run = with-env {STUB_LOG: $log, STUB_RESULT: ({status: "pass"} | to json --raw)} {
    $payload | to json | run-script $SCRIPT --config $config_file
  }
  assert equal $pass_run.exit_code 0 $pass_run.stderr
  assert equal ($pass_run.stdout | from json) {decision: "stop"}
  assert equal (open $log | from json) $payload

  let reject_result = (
    {
      status: "reject"
      reason: "Run the test suite before stopping."
    }
    | to json --raw
  )
  let error_result = (
    {
      status: "error"
      problem: "gateway timeout"
    }
    | to json --raw
  )
  let continue_expected = {
    decision: "continue"
    reason: "Run the test suite before stopping."
  }
  let stop = {decision: "stop"}
  let cases = [
    [env_vars expected stderr_match];
    [{STUB_RESULT: $reject_result} $continue_expected ""]
    [{STUB_RESULT: $error_result} $stop "gateway timeout"]
    [{STUB_ERROR: "checker crashed"} $stop "checker crashed"]
    [{STUB_RESULT: "not json"} $stop "completeness:"]
  ]

  for case in $cases {
    let run = with-env $case.env_vars {
      $payload | to json | run-script $SCRIPT --config $config_file
    }
    let label = ($case.env_vars | to nuon)
    assert equal $run.exit_code 0 $label
    assert equal ($run.stdout | from json) $case.expected $label
    if ($case.stderr_match | is-empty) {
      assert equal $run.stderr "" $label
    } else {
      assert ($run.stderr | str contains $case.stderr_match) $"($label): ($run.stderr)"
    }
  }
}
