#!/usr/bin/env nu

# ==================================================================================================
# Claude Code Skill Gate (PreToolUse)
# ==================================================================================================

use hooks/skill-gate.nu [check-edit check-reviewer]

# PreToolUse reports the main transcript even for tools called by a subagent.
def transcript [input: record]: nothing -> string {
  let session = ($input.transcript_path? | default "")
  if ($input.agent_id? | is-empty) { return $session }
  if ($input.agent_transcript_path? | is-not-empty) { return $input.agent_transcript_path }

  let id = ($input.agent_id | str replace --regex '^agent-' "")
  $session
  | str replace --regex '\.jsonl$' ""
  | path join $"subagents/agent-($id).jsonl"
}

def main [
  --config: path # Wrapper-supplied JSON with skill and guide rules
] {
  let input = (^cat | from json)
  let args = $input.tool_input
  let reason = match $input.tool_name {
    "Edit" | "Write" | "MultiEdit" => {
      if ($input.cwd? | is-not-empty) { cd $input.cwd }
      check-edit (open $config) $args.file_path (transcript $input)
    }
    "Agent" if $args.subagent_type? == "reviewer" => {
      check-reviewer ($args.prompt? | default "")
    }
    _ => null
  }
  if $reason == null { return }

  {
    hookSpecificOutput: {
      hookEventName: "PreToolUse"
      permissionDecision: "deny"
      permissionDecisionReason: $reason
    }
  }
  | to json --raw
}
