#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Completeness Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "completeness.nu")

const STOP = {
  terminationReason: "NO_TOOL_CALL"
  fullyIdle: true
  continuationActive: false
  executionNum: 0
  lastUserInput: "Run the tests."
  finalModelOutput: "I will run the tests."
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
  let cases = [
    ($STOP | update terminationReason "USER_CANCELED")
    ($STOP | update terminationReason "ERROR")
    ($STOP | insert error "network failure")
    ($STOP | update fullyIdle false)
    ($STOP | update continuationActive true)
    ($STOP | update executionNum 1)
    ($STOP | reject lastUserInput)
    ($STOP | update lastUserInput "  ")
    ($STOP | reject finalModelOutput)
    ($STOP | update finalModelOutput "  ")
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

  let pass_run = with-env {STUB_LOG: $log, STUB_RESULT: ({status: "pass"} | to json --raw)} {
    $STOP | to json | run-script $SCRIPT --config $config_file
  }
  assert equal $pass_run.exit_code 0 $pass_run.stderr
  assert equal ($pass_run.stdout | from json) {decision: "stop"}
  assert equal (open $log | from json) ($STOP | select lastUserInput finalModelOutput)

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
      $STOP | to json | run-script $SCRIPT --config $config_file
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

def "test agy completeness reads the final visible transcript response" [] {
  let dir = (mktemp --directory)
  let config_file = (checker-config $dir)
  let log = ($dir | path join "called.jsonl")
  let transcript = ($dir | path join "transcript.jsonl")
  let payload = (
    $STOP
    | reject finalModelOutput
    | insert transcriptPath $transcript
  )
  let final = {
    type: "PLANNER_RESPONSE"
    source: "MODEL"
    status: "DONE"
    content: "The tests passed."
    thinking: "Internal notes"
  }
  let partial = $STOP.finalModelOutput
  let reason = "Finish the task."
  let stub = {
    STUB_RESULT: ({status: "reject", reason: $reason} | to json --raw)
    STUB_LOG: $log
  }
  let cases = [
    [last direct expected];
    [$final null $final.content]
    [$final "  " $final.content]
    [$final $partial $partial]
    [($final | update type "USER_INPUT") null null]
    [($final | update source "SYSTEM") null null]
    [($final | update status "RUNNING") null null]
    [($final | reject content) null null]
    [($final | insert tool_calls [{name: "run_tests"}]) null null]
  ]

  for case in $cases {
    [$final $case.last]
    | each { to json --raw }
    | str join (char nl)
    | save --force $transcript

    let input = if $case.direct == null {
      $payload
    } else {
      $payload | insert finalModelOutput $case.direct
    }
    let run = with-env $stub { $input | to json | run-script $SCRIPT --config $config_file }
    let label = ($case | to nuon)
    assert equal $run.exit_code 0 $run.stderr
    if $case.expected == null {
      assert equal ($run.stdout | from json) {decision: "stop"} $label
      assert (not ($log | path exists)) $label
    } else {
      assert equal ($run.stdout | from json) {decision: "continue", reason: $reason} $label
      assert equal (open $log | from json) {
        lastUserInput: $payload.lastUserInput
        finalModelOutput: $case.expected
      } $label
      rm $log
    }
  }
}
