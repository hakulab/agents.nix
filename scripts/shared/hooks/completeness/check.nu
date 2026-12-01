#!/usr/bin/env nu

# ==================================================================================================
# Completeness Gate Core
# ==================================================================================================
# Stdin: hook payload text -> Stdout: `{ status: "pass" | "reject" | "error", ... }`
# ==================================================================================================

const MAX_TOKENS = 8192

def strip-fences [raw: string]: nothing -> string {
  let trimmed = ($raw | str trim)
  if ($trimmed | str starts-with "```") {
    $trimmed
    | str replace --regex '^```[^\r\n]*\r?\n' ""
    | str replace --regex '\r?\n```\s*$' ""
    | str trim
  } else {
    $trimmed
  }
}

def check [config: record]: nothing -> record {
  let user_input = (^cat)
  let caller = $config.modelCall
  let request = {
    model: $config.model
    maxTokens: $MAX_TOKENS
    json: true
    system: $config.prompt
    user: $user_input
  }
  let run = (
    $request
    | to json
    | ^$caller
    | complete
  )
  if $run.exit_code != 0 {
    return {
      status: "error"
      problem: ($run.stderr | str trim)
    }
  }

  let parsed = (strip-fences $run.stdout | from json)
  if not ($parsed | describe | str starts-with "record") {
    return {
      status: "error"
      problem: "model reply is not a JSON object"
    }
  }

  let ok = ($parsed | get -o ok)
  if ($ok | describe) != "bool" {
    return {
      status: "error"
      problem: "model reply missing boolean ok field"
    }
  }
  if $ok or ($parsed | get -o impossible | default false) == true {
    return {status: "pass"}
  }

  let raw_reason = ($parsed | get -o reason)
  let reason = if ($raw_reason | describe) == "string" {
    $raw_reason | str trim
  } else {
    ""
  }
  if ($reason | is-empty) {
    return {
      status: "error"
      problem: "model reply missing reason"
    }
  }

  {
    status: "reject"
    reason: $reason
  }
}

def main [
  --config: path # Wrapper-supplied JSON with modelCall, model, and prompt
] {
  let result = try {
    check (open $config)
  } catch {|err|
    {
      status: "error"
      problem: $err.msg
    }
  }
  print ($result | to json --raw)
}
