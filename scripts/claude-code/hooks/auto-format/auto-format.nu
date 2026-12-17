#!/usr/bin/env nu

# ==================================================================================================
# Claude Code Auto-Format Hook
# ==================================================================================================

use hooks/auto-format.nu [run-post-tool-use]

def main [
  --config: path # Wrapper-supplied JSON with the formatter
] {
  run-post-tool-use (open $config) {|input, _| [$input.tool_input.file_path] }
}
