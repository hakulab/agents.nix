#!/usr/bin/env nu

# ==================================================================================================
# Project-Scoped Notification Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const PROJECT_NOTIFY = ($SCRIPT_DIR | path join "project-notify.nu")

# Read all JSONL invocations recorded by the notify stub.
def read-calls [log: path]: nothing -> list<list<string>> {
  if not ($log | path exists) {
    return []
  }

  open --raw $log
  | lines
  | where {|line| $line | is-not-empty }
  | each {|line| $line | from json }
}

# Run `project-notify.nu` with the notify stub and return `{run, calls}`.
def run-project-notify [
  args: list<string>
  --stdin-text: string = ""
]: nothing -> record {
  let dir = (mktemp --directory)
  let log = ($dir | path join "notify.jsonl")
  let stub = ($env.NU_TEST_STUBS | path join "notify")

  let run = with-env {NOTIFY_LOG: $log} {
    $stdin_text | run-script $PROJECT_NOTIFY --notify $stub ...$args
  }

  {
    run: $run
    calls: (read-calls $log)
  }
}

# --------------------------------------------------------------------------------------------------
# Argument and flag forwarding
# --------------------------------------------------------------------------------------------------

def "test project-notify forwards app and icon flags and uses payload cwd" [] {
  let payload = ({cwd: "/tmp/workspace/demo-repo"} | to json --raw)
  let result = (
    run-project-notify [
      "Codex"
      "Response complete"
      $payload
      --app
      "codex"
      --icon
      "/tmp/codex.png"
    ]
  )

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    ["--app" "codex" "--icon" "/tmp/codex.png" "Codex" "[demo-repo] Response complete"]
  ]
}

def "test project-notify omits empty app and icon flags" [] {
  let payload = ({cwd: "/tmp/workspace/demo-repo"} | to json --raw)
  let result = (run-project-notify ["Claude Code" "Question asked" $payload])

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    ["Claude Code" "[demo-repo] Question asked"]
  ]
}

def "test project-notify omits trailing space when message is empty" [] {
  let payload = ({cwd: "/tmp/workspace/demo-repo"} | to json --raw)
  let result = (run-project-notify ["Claude Code" "" $payload])

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    ["Claude Code" "[demo-repo]"]
  ]
}

def "test project-notify reads payload cwd from stdin when --stdin is set" [] {
  let payload = ({cwd: "/tmp/workspace/demo-repo"} | to json --raw)
  let result = (
    run-project-notify
      ["Claude Code" "Question asked" --app "claude" --stdin]
      --stdin-text $payload
  )

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    ["--app" "claude" "Claude Code" "[demo-repo] Question asked"]
  ]
}
