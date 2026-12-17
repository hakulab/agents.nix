#!/usr/bin/env nu

# ==================================================================================================
# Oxide Code Comment Gate Hook
# ==================================================================================================

use post-tool-use/comment-gate.nu [run-post-tool-use]

def payload [input: record]: nothing -> list<record> {
  let args = $input.tool_input
  match $input.tool_name {
    "write" => [
      {
        path: $args.path
        text: $args.content
      }
    ]
    "edit" => (
      $args.edits
      | each {|edit|
        {
          path: $args.path
          before: $edit.old_text
          text: $edit.new_text
        }
      }
    )
    _ => []
  }
}

def main [
  --config: path # Wrapper-supplied JSON with the comment-gate checker
] {
  run-post-tool-use (open $config) {|input, _| payload $input }
}
