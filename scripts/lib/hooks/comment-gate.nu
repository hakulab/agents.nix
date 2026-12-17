# ==================================================================================================
# PostToolUse Comment-Gate Library
# ==================================================================================================

use std-rfc/str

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

def gate [config: record, extract_edits: closure]: nothing -> any {
  let input = (^cat | from json)
  if ($input.tool_is_error? | default false) { return null }
  let edits = (do $extract_edits $input $config)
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

# Run a PostToolUse comment-gate hook, extracting edited spans with `extract_edits`.
export def run-post-tool-use [config: record, extract_edits: closure]: nothing -> nothing {
  let out = try {
    gate $config $extract_edits
  } catch {|err|
    unchecked $err.msg
  }
  if $out != null {
    print $out
  }
}
