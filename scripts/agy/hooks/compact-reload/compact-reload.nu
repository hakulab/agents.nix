#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Reload Reminder (PreInvocation)
# ==================================================================================================

def main [] {
  let input = (^cat | from json)
  if $input.invocationNum? != 0 { return "{}" }
  if ($input.artifactDirectoryPath? | is-empty) { return "{}" }
  let transcript = $input.transcriptPath?
  if ($transcript | is-empty) or not ($transcript | path exists) { return "{}" }

  let entries = (
    open --raw $transcript
    | lines
    | where $it =~ "CHECKPOINT|read_file"
    | each {|line| try { $line | from json } }
  )
  let checkpoint = (
    $entries
    | enumerate
    | where item.type? == "CHECKPOINT"
    | last
  )
  let step = $checkpoint.item?.step_index?
  if $step == null { return "{}" }

  let state = ($input.artifactDirectoryPath | path join "scratch/.compact_state.json")
  let previous = (try { open $state | get step_index })
  if ($previous | describe) == "int" and $previous >= $step { return "{}" }

  let paths = (
    $entries
    | take $checkpoint.index
    | where type? == "PLANNER_RESPONSE"
    | each {|entry| $entry.tool_calls? }
    | flatten
    | where name? == "read_file"
    | each {|call|
      let path = $call.args?.Path?
      if ($path | describe) != "string" { return null }
      if not ($path | str starts-with '"') { return $path }
      try { $path | from json }
    }
    | where $it =~ '(^|/)(SKILL\.md|(docs|instructions)/.+\.md)$'
    | uniq
    | where { $in | path exists }
    | each { to json --raw }
    | str join (char nl)
  )
  if ($paths | is-empty) { return "{}" }

  mkdir ($state | path dirname)
  {step_index: $step} | save --force $state
  let message = $"Context was compacted. Reload these skills and guides:(char nl)($paths)"
  {injectSteps: [{systemMessage: {systemMessage: $message}}]} | to json --raw
}
