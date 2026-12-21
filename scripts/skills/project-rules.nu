#!/usr/bin/env nu

# ==================================================================================================
# Skill Rule Projector
# ==================================================================================================
# Projects always-on and glob-scoped skills into static Markdown rules for Claude Code,
# Antigravity, and Oh My Pi, rewriting relative links to absolute store paths.
# ==================================================================================================

use std-rfc/str

# --------------------------------------------------------------------------------------------------
# Frontmatter
# --------------------------------------------------------------------------------------------------

# Parse YAML frontmatter and body from a Markdown document, or return null if absent.
def parse-frontmatter [content: string]: nothing -> oneof<record, nothing> {
  let doc_lines = ($content | lines)
  if ($doc_lines | first) != "---" {
    return null
  }

  let closing = (
    $doc_lines
    | enumerate
    | skip 1
    | where item == "---"
    | first
  )
  if $closing == null or $closing.index <= 1 {
    return null
  }

  let parsed = (
    $doc_lines
    | slice 1..<$closing.index
    | str join "\n"
    | from yaml
  )
  if not ($parsed | describe | str starts-with "record") {
    return null
  }

  let body = (
    $doc_lines
    | skip ($closing.index + 1)
    | str join "\n"
    | str trim --left --char "\n"
  )
  {
    frontmatter: $parsed
    body: $body
  }
}

# Extract a rule spec from canonical frontmatter, or null for on-demand skills.
def extract-rule-spec [fm: record]: nothing -> oneof<record, nothing> {
  let always = (($fm.activation? | describe) == "string" and $fm.activation == "always")
  let globs = if ($fm.on-files? | describe | str starts-with "list") {
    $fm.on-files
    | where {|item| ($item | describe) == "string" }
    | each { str trim }
    | where { is-not-empty }
  } else {
    []
  }
  if not $always and ($globs | is-empty) {
    return null
  }

  let desc = if ($fm.description? | describe) == "string" { $fm.description | str trim } else { "" }
  {
    mode: (if $always { "always" } else { "glob" })
    description: $desc
    globs: $globs
  }
}

# --------------------------------------------------------------------------------------------------
# Rendering
# --------------------------------------------------------------------------------------------------

# Rewrite relative Markdown links outside code fences to absolute paths under skill_dir.
def rewrite-relative-links [body: string, skill_dir: path]: nothing -> string {
  let root = ($skill_dir | path expand --no-symlink)
  mut in_fence = false
  mut out: list<string> = []

  for line in ($body | lines) {
    # Opening or closing backtick or tilde fence line.
    if ($line | str trim) =~ '^(`{3,}[^`]*|~{3,}[^~]*)$' {
      $in_fence = not $in_fence
      $out = ($out | append $line)
      continue
    }

    mut rewritten = $line
    if not $in_fence {
      # Markdown inline link [label](url tail).
      for m in ($line | parse --regex '\[[^\]]*\]\((?<url>[^)\s#]+)(?<tail>[^)]*)\)') {
        if ($m.url =~ '^[a-zA-Z][a-zA-Z0-9+.-]*:') or ($m.url | str starts-with "/") {
          continue
        }
        let candidate = ($root | path join $m.url | path expand --no-symlink)
        if ($candidate | str starts-with $"($root)/") and ($candidate | path exists) {
          let old = $"\(($m.url)($m.tail)\)"
          let new = $"\(($candidate)($m.tail)\)"
          $rewritten = ($rewritten | str replace --all $old $new)
        }
      }
    }
    $out = ($out | append $rewritten)
  }

  $out | str join "\n"
}

# Render a projected rule file for "claude", "agy", or "omp".
def render-rule [harness: string, spec: record, body: string]: nothing -> string {
  let trimmed = ($body | str trim --right --char "\n")
  let normalized = if ($trimmed | is-empty) { "" } else { $"($trimmed)\n" }
  if $harness == "claude" and $spec.mode == "always" {
    return $normalized
  }

  let base = match [$harness $spec.mode] {
    ["claude" _] => {
      {
        paths: $spec.globs
      }
    }
    ["agy" "always"] => {
      {
        trigger: "always_on"
      }
    }
    ["agy" _] => {
      {
        trigger: "glob"
        globs: ($spec.globs | str join ", ")
      }
    }
    ["omp" "always"] => {
      {
        alwaysApply: true
      }
    }
    ["omp" _] => {
      {
        globs: $spec.globs
        alwaysApply: false
      }
    }
    _ => {
      error make {msg: $"Unsupported harness: ($harness)"}
    }
  }

  let fm = if $harness != "claude" and ($spec.description | is-not-empty) {
    $base | insert description $spec.description
  } else {
    $base
  }

  {
    yaml: ($fm | to yaml | str trim --right)
    body: $normalized
  }
  | format pattern (
    "
    ---
    {yaml}
    ---

    {body}
    "
    | str dedent
  )
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Project always-on and glob-scoped skills from a JSON manifest into harness rule directories.
def main [
  --manifest: path # Skill store directories and per-harness gate settings
  --out: path # Output directory receiving rule directories and gate configs
] {
  let settings = (open $manifest)
  let skills = $settings.skills

  let harnesses = ["claude" "agy" "omp"]
  for harness in $harnesses {
    mkdir ($out | path join $harness)
  }

  mut rules = []
  for name in ($skills | columns | sort) {
    let skill_dir = ($skills | get $name)
    let skill_file = ($skill_dir | path join "SKILL.md")
    if not ($skill_file | path exists) {
      continue
    }

    let content = try {
      open --raw $skill_file | into string
    } catch {|err|
      error make {msg: $"Failed to read ($skill_file) as UTF-8: ($err.msg)"}
    }

    let parsed = (parse-frontmatter $content)
    if $parsed == null {
      continue
    }
    let spec = (extract-rule-spec $parsed.frontmatter)
    if $spec == null {
      continue
    }

    for glob in $spec.globs {
      $rules = ($rules | append {
        glob: $glob
        name: $name
      })
    }

    let body = (rewrite-relative-links $parsed.body $skill_dir)
    for harness in $harnesses {
      render-rule $harness $spec $body
      | save --raw --force ($out | path join $harness $"($name).md")
    }
  }

  for gate in ($settings.gates | transpose harness config) {
    let paths = (
      $rules
      | each {|rule|
        {
          glob: $rule.glob
          path: ($gate.config.skillsDir | path join $rule.name "SKILL.md")
        }
      }
    )
    {
      rules: ($gate.config.rules | append $paths)
      reloadPaths: $gate.config.reloadPaths
    }
    | save ($out | path join $"($gate.harness).json")
  }
}
