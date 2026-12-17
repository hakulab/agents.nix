#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Comment-Gate Hook (PreToolUse)
# ==================================================================================================

def payload [input: record]: nothing -> list<record> {
  let args = ($input | get -o toolCall.args | default {})
  match ($input | get -o toolCall.name | default "") {
    "write_file" => [
      {
        path: ($args | get -o Path | default "")
        text: ($args | get -o Content | default "")
      }
    ]
    "edit_file" => {
      let path = ($args | get -o Path | default "")
      let edits = ($args | get -o Edits | default [])
      if ($edits | is-not-empty) {
        $edits
        | each {|e|
          {
            path: $path
            before: ($e | get -o Target | default "")
            text: ($e | get -o Replacement | default "")
          }
        }
      } else {
        [
          {
            path: $path
            before: ($args | get -o Target | default "")
            text: ($args | get -o Replacement | default "")
          }
        ]
      }
    }
    _ => []
  }
}

def allow []: nothing -> string {
  {decision: "allow"} | to json --raw
}

def gate [config: record]: nothing -> string {
  let input = (^cat | from json)
  let edits = (payload $input)
  if ($edits | is-empty) { return (allow) }

  let checker = $config.commentGateCheck
  let run = ($edits | to json | ^$checker | complete)
  if $run.exit_code != 0 {
    print --stderr $"comment-gate: ($run.stderr | str trim)"
    return (allow)
  }
  let res = ($run.stdout | from json)
  match $res.status {
    "reject" => ({decision: "deny", reason: $res.message} | to json --raw)
    "pass" => (allow)
    _ => {
      print --stderr $"comment-gate: ($res.problem)"
      allow
    }
  }
}

def main [
  --config: path # Wrapper-supplied JSON with the comment-gate checker executable
] {
  let out = try {
    gate (open $config)
  } catch {|err|
    print --stderr $"comment-gate: ($err.msg)"
    allow
  }
  print $out
}
