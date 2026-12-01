#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Completeness Hook (Stop)
# ==================================================================================================

const MAX_TOKENS = 8192

def allow []: nothing -> string {
  {decision: "stop"} | to json --raw
}

def should-skip [input: record]: nothing -> bool {
  let err = ($input | get -o error)
  let has_error = if ($err | describe) == "string" {
    $err | str trim | is-not-empty
  } else {
    $err != null and ($err | is-not-empty)
  }
  if $has_error { return true }

  let reason = ($input | get -o terminationReason | default "")
  if ($reason | is-not-empty) and $reason != "NO_TOOL_CALL" {
    return true
  }

  ($input | get -o fullyIdle) == false
}

def strip-fences [raw: string]: nothing -> string {
  let trimmed = ($raw | str trim)
  if ($trimmed | str starts-with "```") {
    $trimmed
    | str replace --regex '^```[a-zA-Z0-9_-]*\r?\n' ""
    | str replace --regex '\r?\n```\s*$' ""
    | str trim
  } else {
    $trimmed
  }
}

def gate [config: record]: nothing -> string {
  let input = (^cat | from json)
  if not ($input | describe | str starts-with "record") {
    print --stderr "completeness: hook input is not a JSON object"
    return (allow)
  }
  if (should-skip $input) { return (allow) }

  let caller = $config.modelCall
  let request = {
    model: $config.model
    maxTokens: $MAX_TOKENS
    json: true
    system: $config.prompt
    user: ($input | to json)
  }
  let run = (
    $request
    | to json
    | ^$caller
    | complete
  )
  if $run.exit_code != 0 {
    print --stderr $"completeness: ($run.stderr | str trim)"
    return (allow)
  }

  let parsed = (strip-fences $run.stdout | from json)
  if not ($parsed | describe | str starts-with "record") {
    print --stderr "completeness: model reply is not a JSON object"
    return (allow)
  }
  let ok = ($parsed | get -o ok)
  if ($ok | describe) != "bool" {
    print --stderr "completeness: model reply missing boolean ok field"
    return (allow)
  }
  if $ok or ($parsed | get -o impossible | default false) == true {
    return (allow)
  }

  let reason = ($parsed | get -o reason | default "" | str trim)
  if ($reason | is-empty) {
    print --stderr "completeness: model reply missing reason"
    return (allow)
  }
  {
    decision: "continue"
    reason: $reason
  }
  | to json --raw
}

def main [
  --config: path # Wrapper-supplied JSON with modelCall, model, and prompt
] {
  let out = try {
    gate (open $config)
  } catch {|err|
    print --stderr $"completeness: ($err.msg)"
    allow
  }
  print $out
}
