#!/usr/bin/env nu

# ==================================================================================================
# Comment Gate Hook
# ==================================================================================================

use std-rfc/str

def payload [input: record, config: record]: nothing -> list<record> {
  let args = $input.tool_input
  match $input.tool_name {
    "Write" => [
      {
        path: $args.file_path
        text: $args.content
      }
    ]
    "Edit" => [
      {
        path: $args.file_path
        before: $args.old_string
        text: $args.new_string
      }
    ]
    "write" => [
      {
        path: $args.path
        text: $args.content
      }
    ]
    "edit" => (
      $args.edits
      | each {|edit|
        {
          path: $args.path
          before: $edit.old_text
          text: $edit.new_text
        }
      }
    )
    "apply_patch" => {
      let parser = $config.patchInput
      $args.command
      | ^$parser
      | from json
      | where action != "Delete"
      | each {|file|
        {
          path: $file.path
          text: ($file.added | str join "\n")
        }
      }
    }
    _ => []
  }
}

def context [message: string]: nothing -> string {
  {
    hookSpecificOutput: {
      hookEventName: "PostToolUse"
      additionalContext: $message
    }
  }
  | to json --raw
}

# A check that could not run still tells the agent, since silence would read as a pass.
def unchecked [problem: string]: nothing -> string {
  print --stderr $"comment-gate: ($problem)"
  context ({problem: $problem} | format pattern (
    "
    The comment gate could not check the text you just wrote, so its comments went unreviewed.
    Reason: {problem}
    "
    | str dedent
  ))
}

def gate [config: record]: nothing -> any {
  let input = (^cat | from json)
  if ($input.tool_is_error? | default false) { return null }
  let edits = (payload $input $config)
  if ($edits | is-empty) { return null }

  let checker = $config.commentGateCheck
  let run = ($edits | to json | ^$checker | complete)
  if $run.exit_code != 0 {
    return (unchecked ($run.stderr | str trim))
  }
  let res = ($run.stdout | from json)
  match $res.status {
    "pass" => null
    "reject" => (context $res.message)
    _ => {
      print --stderr $"comment-gate: ($res.problem)"
      context $res.message
    }
  }
}

def main [
  --config: path # Wrapper-supplied JSON with the comment-gate checker and patch parser
] {
  let out = try {
    gate (open $config)
  } catch {|err|
    unchecked $err.msg
  }
  if $out != null {
    print $out
  }
}
