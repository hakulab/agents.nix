#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Completeness Hook (Stop)
# ==================================================================================================

def allow []: nothing -> string {
  {decision: "stop"} | to json --raw
}

def eligible [input: record]: nothing -> bool {
  (
    $input.fullyIdle? == true and
    $input.terminationReason? == "NO_TOOL_CALL" and
    $input.continuationActive? == false and
    ($input.error? | default "") == ""
  )
}

def nonblank-string [value: any]: nothing -> string {
  if ($value | describe) == "string" and ($value | str trim | is-not-empty) {
    $value
  } else {
    ""
  }
}

def final-reply [transcript: string]: nothing -> string {
  # Earlier transcript entries can belong to a previous turn.
  let line = (^tail -n 1 -- ($transcript | path expand) | complete)
  if $line.exit_code != 0 { return "" }

  let entry = (try { $line.stdout | from json } catch { null })
  match $entry {
    {
      type: "PLANNER_RESPONSE"
      source: "MODEL"
      status: "DONE"
      content: $content
    } if ($entry.tool_calls? | is-empty) => (nonblank-string $content)
    _ => ""
  }
}

def gate [config: record]: nothing -> string {
  let input = (^cat | from json)
  if not ($input | describe | str starts-with "record") {
    print --stderr "completeness: hook input is not a JSON object"
    return (allow)
  }
  if not (eligible $input) { return (allow) }

  let request = (nonblank-string $input.lastUserInput?)
  let transcript = (nonblank-string $input.transcriptPath?)
  if ($request | is-empty) or ($transcript | is-empty) { return (allow) }

  let reply = (final-reply $transcript)
  if ($reply | is-empty) { return (allow) }

  let checker = $config.completenessCheck
  let run = (
    {request: $request, reply: $reply}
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
