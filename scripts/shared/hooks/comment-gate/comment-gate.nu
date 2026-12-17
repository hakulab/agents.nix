#!/usr/bin/env nu

# ==================================================================================================
# Comment Gate Hook
# ==================================================================================================

use post-tool-use/comment-gate.nu [run-post-tool-use]

def payload [input: record, config: record]: nothing -> list<record> {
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
    "apply_patch" => {
      let parser = $config.patchInput
      $args.command
      | ^$parser
      | from json
      | where action != "Delete"
      | each {|file|
        {
          path: $file.path
          text: ($file.added | str join "\n")
        }
      }
    }
    _ => []
  }
}

def main [
  --config: path # Wrapper-supplied JSON with the comment-gate checker and patch parser
] {
  run-post-tool-use (open $config) {|input, config| payload $input $config }
}
