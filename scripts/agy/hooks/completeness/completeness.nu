#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Completeness Hook (Stop)
# ==================================================================================================

def allow []: nothing -> string {
  {decision: "stop"} | to json --raw
}

def should-skip [input: record]: nothing -> bool {
  let execution = ($input | get -o executionNum)
  if (
    ($input | get -o continuationActive) == true or
    (($execution | describe) == "int" and $execution > 0)
  ) {
    return true
  }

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

def nonblank-string [value: any]: nothing -> string {
  if ($value | describe) == "string" and ($value | str trim | is-not-empty) {
    $value
  } else {
    ""
  }
}

def final-output [input: record]: nothing -> string {
  let output = (nonblank-string ($input | get -o finalModelOutput))
  if ($output | is-not-empty) { return $output }

  let transcript = (nonblank-string ($input | get -o transcriptPath))
  if ($transcript | is-empty) { return "" }

  # Earlier transcript entries can belong to a previous turn.
  let line = (^tail -n 1 -- ($transcript | path expand) | complete)
  if $line.exit_code != 0 { return "" }

  let entry = (try { $line.stdout | from json } catch { null })
  if not ($entry | describe | str starts-with "record") { return "" }

  if (
    ($entry | get -o type) == "PLANNER_RESPONSE" and
    ($entry | get -o source) == "MODEL" and
    ($entry | get -o status) == "DONE" and
    ($entry | get -o tool_calls | is-empty)
  ) {
    nonblank-string ($entry | get -o content)
  } else {
    ""
  }
}

def gate [config: record]: nothing -> string {
  let input = (^cat | from json)
  if not ($input | describe | str starts-with "record") {
    print --stderr "completeness: hook input is not a JSON object"
    return (allow)
  }
  if (should-skip $input) { return (allow) }

  let request = (nonblank-string ($input | get -o lastUserInput))
  if ($request | is-empty) { return (allow) }
  let output = (final-output $input)
  if ($output | is-empty) { return (allow) }

  let checker = $config.completenessCheck
  let run = (
    {
      lastUserInput: $request
      finalModelOutput: $output
    }
    | to json
    | ^$checker
    | complete
  )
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
