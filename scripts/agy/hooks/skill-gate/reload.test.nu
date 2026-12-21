#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Skill Reload Reminder Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "reload.nu")

def invoke [event: record, config: path]: nothing -> string {
  let run = (
    $event
    | to json
    | run-script $SCRIPT --config $config
  )
  assert equal $run.exit_code 0 $run.stderr
  $run.stdout | str trim
}

def "test agy reminds only on the first invocation once per checkpoint" [] {
  let dir = (mktemp --directory)
  let config = ($dir | path join "config.json")
  let skill = "/nix/SKILL.md"
  {reloadPaths: [$skill]}
  | to json
  | save $config
  let event = {
    invocationNum: 0
    artifactDirectoryPath: $dir
    transcriptPath: ($dir | path join "transcript.jsonl")
  }
  let read = {
    name: "read_file"
    args: {Path: ($skill | to json --raw)}
  }
  let entry = {
    type: "PLANNER_RESPONSE"
    tool_calls: [$read]
  }
  for step in [3 9] {
    let checkpoint = {
      type: "CHECKPOINT"
      step_index: $step
    }
    [$entry $checkpoint]
    | each { to json --raw }
    | str join (char nl)
    | save --force $event.transcriptPath

    assert equal (invoke ($event | update invocationNum 1) $config) ""
    let reminder = (invoke $event $config | from json)
    let message = $"Context was compacted. Reload these skills and guides:(char nl)($skill)"
    assert equal $reminder {injectSteps: [{systemMessage: {systemMessage: $message}}]}
    assert equal (invoke $event $config) ""
  }
}
