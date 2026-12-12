#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Completeness Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "completeness.nu")

const FINAL = {
  type: "PLANNER_RESPONSE"
  source: "MODEL"
  status: "DONE"
  content: "I will run the tests."
  thinking: "Internal notes"
}

def stop-event [dir: path]: nothing -> record {
  let path = ($dir | path join "transcript.jsonl")
  $FINAL | to json --raw | save $path
  {
    lastUserInput: "Run the tests."
    transcriptPath: $path
    fullyIdle: true
    continuationActive: false
    terminationReason: "NO_TOOL_CALL"
    error: ""
  }
}

def checker-config [dir: path]: nothing -> path {
  let file = ($dir | path join "config.json")
  {completenessCheck: ($env.NU_TEST_STUBS | path join "completeness-check")}
  | to json
  | save $file
  $file
}

def "test agy completeness fast-paths without calling completenessCheck" [] {
  let dir = (mktemp --directory)
  let log = ($dir | path join "called.jsonl")
  let config_file = (checker-config $dir)
  let event = (stop-event $dir)
  let cases = [
    ($event | update terminationReason "USER_CANCELED")
    ($event | update error "network failure")
    ($event | update fullyIdle false)
    ($event | update continuationActive true)
    ($event | update lastUserInput "  ")
    ($event | reject transcriptPath)
    ($event | update transcriptPath ($dir | path join "missing.jsonl"))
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
  let config_file = (checker-config $dir)
  let event = (stop-event $dir)

  let pass_run = with-env {STUB_LOG: $log, STUB_RESULT: ({status: "pass"} | to json --raw)} {
    $event | to json | run-script $SCRIPT --config $config_file
  }
  assert equal $pass_run.exit_code 0 $pass_run.stderr
  assert equal ($pass_run.stdout | from json) {decision: "stop"}
  assert equal (open $log | from json) {
    request: $event.lastUserInput
    reply: $FINAL.content
  }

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
      $event | to json | run-script $SCRIPT --config $config_file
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

def "test agy completeness stops when the last transcript entry has no final reply" [] {
  let dir = (mktemp --directory)
  let config_file = (checker-config $dir)
  let log = ($dir | path join "called.jsonl")
  let event = (stop-event $dir)
  let stub = {
    STUB_RESULT: ({status: "reject", reason: "should not run"} | to json --raw)
    STUB_LOG: $log
  }
  let cases = [
    {type: "USER_INPUT", source: "USER", status: "DONE", content: "What changed?"}
    ($FINAL | update status "RUNNING")
    ($FINAL | reject content)
    ($FINAL | update content "  ")
    ($FINAL | insert tool_calls [{name: "run_tests"}])
  ]

  for last in $cases {
    [$FINAL $last]
    | each { to json --raw }
    | str join (char nl)
    | save --force $event.transcriptPath

    let run = with-env $stub { $event | to json | run-script $SCRIPT --config $config_file }
    let label = ($last | to nuon)
    assert equal $run.exit_code 0 $run.stderr
    assert equal ($run.stdout | from json) {decision: "stop"} $label
    assert (not ($log | path exists)) $label
  }
}
