#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Compact Reload Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "compact-reload.nu")

def invoke [event: record]: nothing -> record {
  let run = ($event | to json | run-script $SCRIPT)
  assert equal $run.exit_code 0 $run.stderr
  $run.stdout | from json
}

def read-file [path: string]: nothing -> record {
  {
    name: "read_file"
    args: {Path: ($path | to json --raw)}
  }
}

def response [calls: list]: nothing -> record {
  {
    type: "PLANNER_RESPONSE"
    tool_calls: $calls
  }
}

def checkpoint [step: int]: nothing -> record {
  {
    type: "CHECKPOINT"
    step_index: $step
  }
}

def "test agy reminds once per checkpoint about distinct prior reads" [] {
  let dir = (mktemp --directory)
  let event = {
    invocationNum: 0
    transcriptPath: ($dir | path join "transcript.jsonl")
    artifactDirectoryPath: $dir
  }
  cd $dir
  let skill_path = ($dir | path join "skills/nix/SKILL.md")
  let writing = ($dir | path join "instructions/writing.md")
  mkdir "skills/nix" "docs" "instructions"
  touch $skill_path $writing "docs/setup.md" "docs/later.md" "README.md" "docs/setup.txt"

  let skill = (read-file $skill_path)
  let guide = {
    name: "read_file"
    args: {Path: "docs/setup.md"}
  }
  let ignored = [
    (read-file "README.md")
    (read-file "docs/setup.txt")
    (read-file ($dir | path join "deleted-worktree/docs/guide.md"))
    ($guide | update name "write_file")
  ]
  let entries = [
    (response $ignored)
    (checkpoint 2)
    (response [$skill $skill])
    (checkpoint 4)
    (response [$guide (read-file $writing)])
    (checkpoint 6)
    (response [(read-file "docs/later.md")])
  ]
  let cases = [
    [count paths];
    [1 []]
    [3 []]
    [5 [($skill_path | to json --raw)]]
    [7 [($skill_path | to json --raw) '"docs/setup.md"' ($writing | to json --raw)]]
  ]

  mkdir ($dir | path join "scratch")
  '{"step_index":' | save --raw ($dir | path join "scratch/.compact_state.json")

  for case in $cases {
    $entries
    | first $case.count
    | each { to json --raw }
    | str join (char nl)
    | save --force $event.transcriptPath

    let expected = if ($case.paths | is-empty) {
      {}
    } else {
      let message = (
        ["Context was compacted. Reload these skills and guides:" ...$case.paths]
        | str join (char nl)
      )
      {injectSteps: [{systemMessage: {systemMessage: $message}}]}
    }

    assert equal (invoke ($event | update invocationNum 1)) {}
    assert equal (invoke $event) $expected ($case | to nuon)
    assert equal (invoke $event) {}
  }
}
