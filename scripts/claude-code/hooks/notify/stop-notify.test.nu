#!/usr/bin/env nu

# ==================================================================================================
# Claude Code Stop Notification Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const STOP_NOTIFY = ($SCRIPT_DIR | path join "stop-notify.nu")

# Read all JSONL invocations recorded by the project-notify stub.
def read-calls [log: path]: nothing -> list<record> {
  if not ($log | path exists) {
    return []
  }

  open --raw $log
  | lines
  | where {|line| $line | is-not-empty }
  | each {|line| $line | from json }
}

# Write a list of transcript records to a JSONL file and return its path.
def write-transcript [dir: path, entries: list<record>]: nothing -> path {
  let path = ($dir | path join "transcript.jsonl")
  $entries
  | each {|entry| $entry | to json --raw }
  | str join "\n"
  | save --force $path
  $path
}

# Run `stop-notify.nu` with the project-notify stub, returning `{run, calls}`.
def run-stop-notify [event: string]: nothing -> record {
  let dir = (mktemp -d)
  let log = ($dir | path join "notify.jsonl")
  let config_file = ($dir | path join "config.json")

  {
    projectNotify: ($env.NU_TEST_STUBS | path join "project-notify")
  }
  | to json
  | save $config_file

  let run = with-env {NOTIFY_LOG: $log} {
    $event | run-script $STOP_NOTIFY --config $config_file
  }

  {
    run: $run
    calls: (read-calls $log)
  }
}

# --------------------------------------------------------------------------------------------------
# Suppression
# --------------------------------------------------------------------------------------------------

def "test stop-notify skips when stop hook is active" [] {
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: true
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls []
}

def "test stop-notify skips while background Agent task is unresolved" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "assistant"
        message: {
          content: [
            {
              type: "tool_use"
              id: "tu_agent_1"
              name: "Agent"
              input: {
                description: "Run checks"
                run_in_background: true
              }
            }
          ]
        }
      }
      {
        type: "user"
        toolUseResult: {
          isAsync: true
          status: "async_launched"
          agentId: "agent_abc123"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_agent_1"
              content: "Async agent launched"
            }
          ]
        }
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls []
}

def "test stop-notify skips while background Bash task is unresolved or only queued" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "user"
        toolUseResult: {
          backgroundTaskId: "b_cmd_42"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_bash_1"
              content: "Command running in background"
            }
          ]
        }
      }
      {
        type: "queue-operation"
        operation: "enqueue"
        content: "<task-notification><task-id>b_cmd_42</task-id><status>completed</status></task-notification>"
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls []
}

# --------------------------------------------------------------------------------------------------
# Task resolution
# --------------------------------------------------------------------------------------------------

def "test stop-notify notifies once all background tasks resolve" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "user"
        toolUseResult: {
          isAsync: true
          status: "async_launched"
          agentId: "agent_1"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_1"
              content: "launched"
            }
          ]
        }
      }
      {
        type: "user"
        toolUseResult: {
          backgroundTaskId: "b_2"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_2"
              content: "running"
            }
          ]
        }
      }
      {
        type: "user"
        message: {
          content: "<task-notification><task-id>agent_1</task-id><tool-use-id>tu_1</tool-use-id><status>completed</status></task-notification>"
        }
      }
      {
        type: "user"
        message: {
          content: "<task-notification><task-id>b_2</task-id><status>completed</status></task-notification>"
        }
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    {
      args: ["Claude Code" "Response complete" "--app" "claude" "--stdin"]
      stdin: $event
    }
  ]
}

def "test stop-notify resolves multiple task-notification blocks in one message" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "user"
        toolUseResult: {
          isAsync: true
          status: "async_launched"
          agentId: "agent_m1"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_m1"
              content: "launched"
            }
          ]
        }
      }
      {
        type: "user"
        toolUseResult: {
          backgroundTaskId: "b_m2"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_m2"
              content: "running"
            }
          ]
        }
      }
      {
        type: "user"
        message: {
          content: "<task-notification><task-id>agent_m1</task-id><status>completed</status></task-notification>\n<task-notification><task-id>b_m2</task-id><status>completed</status></task-notification>"
        }
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    {
      args: ["Claude Code" "Response complete" "--app" "claude" "--stdin"]
      stdin: $event
    }
  ]
}

def "test stop-notify resolves background task from queued-command attachment" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "user"
        toolUseResult: {
          backgroundTaskId: "b_att_1"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_att_1"
              content: "running"
            }
          ]
        }
      }
      {
        type: "attachment"
        attachment: {
          type: "queued_command"
          prompt: "<task-notification><task-id>b_att_1</task-id><status>completed</status></task-notification>"
        }
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    {
      args: ["Claude Code" "Response complete" "--app" "claude" "--stdin"]
      stdin: $event
    }
  ]
}

def "test stop-notify notifies when background launch fails or TaskStop resolves it" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "assistant"
        message: {
          content: [
            {
              type: "tool_use"
              id: "tu_err"
              name: "Bash"
              input: {
                command: "sleep 1"
                run_in_background: true
              }
            }
          ]
        }
      }
      {
        type: "user"
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_err"
              is_error: true
              content: "denied"
            }
          ]
        }
      }
      {
        type: "user"
        toolUseResult: {
          backgroundTaskId: "b_stopped"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_stop"
              content: "running"
            }
          ]
        }
      }
      {
        type: "assistant"
        message: {
          content: [
            {
              type: "tool_use"
              id: "tu_task_stop"
              name: "TaskStop"
              input: {
                task_id: "b_stopped"
              }
            }
          ]
        }
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    {
      args: ["Claude Code" "Response complete" "--app" "claude" "--stdin"]
      stdin: $event
    }
  ]
}

def "test stop-notify drops placeholder when tool result has no async task id" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "assistant"
        message: {
          content: [
            {
              type: "tool_use"
              id: "tu_teammate_1"
              name: "Agent"
              input: {
                description: "Spawn teammate"
                run_in_background: true
              }
            }
          ]
        }
      }
      {
        type: "user"
        toolUseResult: {
          status: "teammate_spawned"
          agentId: "teammate_1"
        }
        message: {
          content: [
            {
              type: "tool_result"
              tool_use_id: "tu_teammate_1"
              content: "Teammate spawned"
            }
          ]
        }
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    {
      args: ["Claude Code" "Response complete" "--app" "claude" "--stdin"]
      stdin: $event
    }
  ]
}

# --------------------------------------------------------------------------------------------------
# Malformed transcript entries
# --------------------------------------------------------------------------------------------------

def "test stop-notify ignores non-record message fields without error" [] {
  let dir = (mktemp -d)
  let transcript = (
    write-transcript $dir [
      {
        type: "system"
        message: "compact boundary"
      }
      {
        type: "user"
        message: "plain string message"
      }
      {
        type: "assistant"
        message: {
          content: [
            {
              type: "tool_use"
              id: "tu_bad_input"
              name: "Bash"
              input: "not-a-record"
            }
          ]
        }
      }
      {
        type: "attachment"
        attachment: "not-a-record"
      }
    ]
  )
  let event = (
    {
      cwd: "/tmp/workspace/demo-repo"
      stop_hook_active: false
      transcript_path: $transcript
    }
    | to json --raw
  )
  let result = (run-stop-notify $event)

  assert equal $result.run.exit_code 0 $result.run.stderr
  assert equal $result.calls [
    {
      args: ["Claude Code" "Response complete" "--app" "claude" "--stdin"]
      stdin: $event
    }
  ]
}
