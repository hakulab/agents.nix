#!/usr/bin/env nu

# ==================================================================================================
# Auto-Format Hook
# ==================================================================================================

use post-tool-use/auto-format.nu [run-post-tool-use]

def collect-paths [input: record, config: record]: nothing -> list<string> {
  let args = $input.tool_input
  if $input.tool_name == "apply_patch" {
    let parser = $config.patchInput
    $args.command
    | ^$parser
    | from json
    | where action != "Delete"
    | get path
  } else {
    [$args.file_path]
  }
}

def main [
  --config: path # Wrapper-supplied JSON with the formatter and input parser
] {
  run-post-tool-use (open $config) {|input, config| collect-paths $input $config }
}
