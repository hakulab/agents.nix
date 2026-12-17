#!/usr/bin/env nu

# ==================================================================================================
# Oxide Code Auto-Format Hook
# ==================================================================================================

use post-tool-use/auto-format.nu [run-post-tool-use]

def collect-paths [input: record]: nothing -> list<string> {
  let args = $input.tool_input
  if ($args.path? == null) { [] } else { [$args.path] }
}

def main [
  --config: path # Wrapper-supplied JSON with the formatter
] {
  run-post-tool-use (open $config) {|input, _| collect-paths $input }
}
