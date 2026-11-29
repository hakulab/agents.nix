#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Auto-Format Hook (PostToolUse)
# ==================================================================================================

def format-edited [config: record]: nothing -> nothing {
  let input = (^cat | from json)
  if ($input | get -o error | default "" | is-not-empty) { return }
  let path = ($input | get -o toolCall.args.Path | default "")
  if ($path | is-empty) { return }

  cd ($input | get -o cwd | default ".")
  let formatter = $config.fileFormatter
  let run = (^$formatter ($path | path expand) | complete)
  if ($run.stderr | is-not-empty) { print --stderr --no-newline $run.stderr }
  let report = ($run.stdout | str trim)
  if ($report | is-not-empty) { print --stderr $report }
}

def main [
  --config: path # Wrapper-supplied JSON with the file formatter executable
] {
  try { format-edited (open $config) }
  print "{}"
}
