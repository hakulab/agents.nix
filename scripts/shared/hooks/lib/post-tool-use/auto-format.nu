# ==================================================================================================
# PostToolUse Auto-Format Library
# ==================================================================================================

def format-edited [config: record, extract_paths: closure]: nothing -> any {
  let input = (^cat | from json)
  if ($input.tool_is_error? | default false) { return null }
  cd $input.cwd
  let paths = (do $extract_paths $input $config | path expand)
  if ($paths | is-empty) { return null }

  let formatter = $config.fileFormatter
  let run = (^$formatter ...$paths | complete)
  if ($run.stderr | is-not-empty) { print --stderr --no-newline $run.stderr }
  let report = ($run.stdout | str trim)
  if ($report | is-empty) { return null }

  {
    hookSpecificOutput: {
      hookEventName: "PostToolUse"
      additionalContext: $report
    }
  }
  | to json --raw
}

# Run a PostToolUse auto-format hook, extracting edited file paths with `extract_paths`.
export def run-post-tool-use [config: record, extract_paths: closure]: nothing -> nothing {
  let out = try {
    format-edited $config $extract_paths
  } catch {
    null
  }
  if $out != null { print $out }
}
