#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Completeness Hook (Stop)
# ==================================================================================================

def allow []: nothing -> string {
  {decision: "stop"} | to json --raw
}

def should-skip [input: record]: nothing -> bool {
  let err = ($input | get -o error)
  if ($err | describe) == "string" and ($err | str trim | is-not-empty) {
    return true
  }

  let reason = ($input | get -o terminationReason | default "")
  if ($reason | is-not-empty) and $reason != "NO_TOOL_CALL" {
    return true
  }

  ($input | get -o fullyIdle) == false
}

def gate [config: record]: nothing -> string {
  let input = (^cat | from json)
  if not ($input | describe | str starts-with "record") {
    print --stderr "completeness: hook input is not a JSON object"
    return (allow)
  }
  if (should-skip $input) { return (allow) }

  let checker = $config.completenessCheck
  let run = ($input | to json | ^$checker | complete)
  if $run.exit_code != 0 {
    print --stderr $"completeness: ($run.stderr | str trim)"
    return (allow)
  }

  let res = ($run.stdout | from json)
  match ($res | get -o status | default "") {
    "reject" => ({decision: "continue", reason: $res.reason} | to json --raw)
    "pass" => (allow)
    _ => {
      print --stderr $"completeness: ($res | get -o problem | default 'unknown error')"
      allow
    }
  }
}

def main [
  --config: path # Wrapper-supplied JSON with the completeness checker executable
] {
  let out = try {
    gate (open $config)
  } catch {|err|
    print --stderr $"completeness: ($err.msg)"
    allow
  }
  print $out
}
