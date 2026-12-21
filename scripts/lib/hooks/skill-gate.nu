# ==================================================================================================
# Skill Gate
# ==================================================================================================

# Match on-files wildcards without requiring a new file to exist.
def matches [file: string, glob: string]: nothing -> bool {
  let pattern = (
    $glob
    | str escape-regex
    | str replace --all --regex '\\\[((?:\w|\\?-)+)\\\]' {|chars|
      "[" + ($chars | str replace --all '\-' "-") + "]"
    }
    | str replace --all --regex '\\\{([^{}]+)\\\}' {|choices|
      "(?:" + ($choices | str replace --all "," "|") + ")"
    }
    | str replace --all '\*\*/' '(?:.*/)?'
    | str replace --all '\*\*' '.*'
    | str replace --all '\*' '[^/]*'
    | str replace --all '\?' '[^/]'
  )
  let target = if ($glob | str starts-with "/") {
    $"/($file)"
  } else if "/" in $glob {
    $file
  } else {
    $file | path basename
  }
  try { $target =~ ("^" + $pattern + "$") } catch { false }
}

def reads [entry: record, failed: list]: nothing -> list {
  match $entry.type? {
    "PLANNER_RESPONSE" => {
      $entry.tool_calls?
      | default []
      | each {|call|
        if ($call | describe) !~ "^record" { return null }
        if $call.name? == "read_file" {
          # AGY serializes each argument as JSON in the transcript.
          let path = ($call | get -o args.Path)
          if ($path | describe) != "string" { return null }
          if ($path | str starts-with '"') { try { $path | from json } } else { $path }
        }
      }
    }
    "assistant" => {
      $entry.message.content?
      | default []
      | each {|block|
        if ($block | describe) !~ "^record" { return null }
        if $block.type? == "tool_use" and $block.name? == "Read" and $block.id? not-in $failed {
          let path = ($block | get -o input.file_path)
          if ($path | describe) == "string" { $path }
        }
      }
    }
    _ => []
  }
}

def history [transcript: string]: nothing -> record {
  mut current = []
  mut previous = []
  mut checkpoint: any = null
  if ($transcript | is-not-empty) and ($transcript | path exists) {
    let entries = (
      open --raw $transcript
      | lines
      | where $it =~ 'CHECKPOINT|compact_boundary|isCompactSummary|read_file|Read|is_error'
      | each {|line| try { $line | from json } }
      | where {|entry| ($entry | describe) =~ "^record" }
    )
    let failed = (
      $entries
      | where {|entry| $entry.type? == "user" }
      | each {|entry| $entry | get -o message.content }
      | flatten
      | where {|block| ($block | describe) =~ "^record" }
      | each {|block|
        if $block.type? == "tool_result" and $block.is_error? == true { $block.tool_use_id? }
      }
    )
    for entry in $entries {
      if (
        $entry.type? == "CHECKPOINT" or
        $entry.subtype? == "compact_boundary" or
        $entry.isCompactSummary? == true
      ) {
        $checkpoint = $entry.step_index?
        $previous = $current
        $current = []
      } else {
        $current = ($current | append (reads $entry $failed))
      }
    }
  }
  {
    current: ($current | path expand)
    previous: ($previous | path expand)
    checkpoint: $checkpoint
  }
}

# Return a denial only for required paths missing from the current context.
export def check-edit [config: record, file: string, transcript: string]: nothing -> any {
  let absolute = ($file | path expand --no-symlink)
  let relative = (try { $absolute | path relative-to $env.PWD } catch { $absolute })
  let required = (
    $config.rules
    | where {|rule| matches $relative $rule.glob }
    | each {|rule| $rule.path }
    | uniq
  )
  if ($required | is-empty) { return null }

  let seen = (history $transcript).current
  let missing = ($required | where {|path| ($path | path expand) not-in $seen })
  if ($missing | is-not-empty) {
    $"Read these files before editing:\n($missing | str join (char nl))"
  }
}

# Return the latest AGY checkpoint and the configured files read in the preceding context.
export def reload [config: record, transcript: string]: nothing -> any {
  let state = (history $transcript)
  if $state.checkpoint == null { return null }
  {
    step_index: $state.checkpoint
    paths: (
      $config.reloadPaths | where {|path| ($path | path expand) in $state.previous }
    )
  }
}

# Reviewer dispatches must reference the review skill or assign a review lens.
export def check-reviewer [prompt: string]: nothing -> any {
  let skill = '(?i)(\breview/skill\.md\b|\breview`?\s+skill\b(?!-)|\$review\b|\bskill\s+`?review\b)'
  let assignment = '(?i)\b(?:lens\s*[:=-]|(?:your lens is|lens of)\b)\s*\w'
  let label = '(?im)^\s*[\w-]+\s+lens\s*(?:[.:,;-]|$)'
  let lens = '(?i)\buse (?:the|an?)\s+(?!suitable\b)[\w-]+\s+lens\b'
  if $prompt !~ $skill and $prompt !~ $assignment and $prompt !~ $label and $prompt !~ $lens {
    'Give the reviewer an instruction such as "Use the review skill." or "Lens: security".'
  }
}
