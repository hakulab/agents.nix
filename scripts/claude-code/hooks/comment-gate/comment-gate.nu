#!/usr/bin/env nu

# ==================================================================================================
# Claude Code Comment-Gate Hook
# ==================================================================================================

use hooks/comment-gate.nu [run-post-tool-use]

def payload [input: record]: nothing -> list<record> {
  let args = $input.tool_input
  match $input.tool_name {
    "Write" => [
      {
        path: $args.file_path
        text: $args.content
      }
    ]
    "Edit" => [
      {
        path: $args.file_path
        before: $args.old_string
        text: $args.new_string
      }
    ]
    _ => []
  }
}

def main [
  --config: path # Wrapper-supplied JSON with the comment-gate checker
] {
  run-post-tool-use (open $config) {|input, _| payload $input }
}
