#!/usr/bin/env nu

# ==================================================================================================
# Auto-Format Hook
# ==================================================================================================

def is-agy [input: any]: nothing -> bool {
  ($input | describe | str starts-with "record") and (($input | get -o toolCall) != null)
}

def collect-paths [input: record, parser: string]: nothing -> list<string> {
  if (is-agy $input) {
    if ($input | get -o error | default "" | is-not-empty) {
      return []
    }
    let path = ($input | get -o toolCall.args.Path | default "")
    if ($path | is-empty) { [] } else { [$path] }
  } else {
    let args = $input.tool_input
    if $input.tool_name == "apply_patch" {
      $args.command
      | ^$parser
      | from json
      | where action != "Delete"
      | get path
    } else {
      [$args.file_path]
    }
  }
}

def format-edited [input: record, config: record]: nothing -> any {
  let agy = (is-agy $input)
  cd $input.cwd
  let paths = (collect-paths $input $config.patchInput | path expand)
  if ($paths | is-empty) {
    return (if $agy { "{}" } else { null })
  }

  let formatter = $config.fileFormatter
  let run = (^$formatter ...$paths | complete)
  if ($run.stderr | is-not-empty) { print --stderr --no-newline $run.stderr }
  let report = ($run.stdout | str trim)
  if $agy {
    if ($report | is-not-empty) { print --stderr $report }
    return "{}"
  }
  if ($report | is-empty) { return null }

  {
    hookSpecificOutput: {
      hookEventName: "PostToolUse"
      additionalContext: $report
    }
  }
  | to json --raw
}

def main [
  --config: path # Wrapper-supplied JSON with the formatter and input parser
] {
  let input = try { ^cat | from json } catch { null }
  if $input == null { return }
  let agy = (is-agy $input)
  let out = try {
    format-edited $input (open $config)
  } catch {
    if $agy { "{}" } else { null }
  }
  if $out != null { print $out }
}
