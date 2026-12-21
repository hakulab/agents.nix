#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Skill Gate (PreToolUse)
# ==================================================================================================

use hooks/skill-gate.nu [check-edit check-reviewer]

def main [
  --config: path # Wrapper-supplied JSON with skill and guide rules
] {
  let input = (^cat | from json)
  let call = $input.toolCall
  let reason = match $call.name {
    "edit_file" | "write_file" => {
      if ($input.cwd? | is-not-empty) { cd $input.cwd }
      check-edit (open $config) $call.args.Path ($input.transcriptPath? | default "")
    }
    "invoke_subagent" => {
      $call.args.Subagents?
      | default [$call.args]
      | where {|agent| $agent.TypeName? == "reviewer" }
      | each {|agent| check-reviewer ($agent.Prompt? | default "") }
      | get -o 0
    }
    _ => null
  }
  if $reason == null {
    {decision: "allow"}
  } else {
    {
      decision: "deny"
      reason: $reason
    }
  }
  | to json --raw
}
