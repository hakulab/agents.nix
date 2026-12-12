# ==================================================================================================
# Shared Module Rendered Artifact Assertions
# ==================================================================================================

use std/assert
use std-rfc/str

# --------------------------------------------------------------------------------------------------
# Artifact checks
# --------------------------------------------------------------------------------------------------

def check-cua-wrapper [wrapper: string] {
  assert ($wrapper | str contains 'export PATH="${PATH:+$PATH:}/opt/homebrew/bin:/usr/local/bin"')
  assert ($wrapper | str contains 'exec cua-driver mcp "$@"')
}

def expected-doc [frontmatter: string, body: string]: nothing -> string {
  if ($frontmatter | is-empty) {
    return $"($body)\n"
  }

  let doc = (
    {
      frontmatter: $frontmatter
      body: $body
    }
    | format pattern (
      "
      ---
      {frontmatter}
      ---

      {body}
      "
      | str dedent
    )
  )
  $"($doc)\n"
}

def check-projected-rules [rules_dir: path, glob_skill_source: path] {
  let guide_path = ($glob_skill_source | path join "references/guide.md")

  let expected_glob_body = (
    {guide: $guide_path}
    | format pattern (
      "
      # Nix Rules

      See [the guide]({guide}#style), [escape](../secret.md), and [web](https://example.com).

      ```markdown
      [fenced](references/guide.md)
      ```
      "
      | str dedent
    )
  )

  let expected_always_body = (
    "
    # Global Rules

    Verify changes before finishing.
    "
    | str dedent
  )

  for harness in ["claude" "agy" "omp"] {
    let files = (
      ls ($rules_dir | path join $harness)
      | get name
      | path basename
      | sort
    )
    assert equal $files ["always-rules.md" "nix-rules.md"] $harness
  }

  let expected_rules = [
    {
      path: "claude/nix-rules.md"
      frontmatter: (
        '
        paths:
        - "**/*.nix"
        '
        | str dedent
      )
      body: $expected_glob_body
    }
    {
      path: "claude/always-rules.md"
      frontmatter: ""
      body: $expected_always_body
    }
    {
      path: "agy/nix-rules.md"
      frontmatter: (
        '
        trigger: glob
        globs: "**/*.nix"
        description: Nix module conventions
        '
        | str dedent
      )
      body: $expected_glob_body
    }
    {
      path: "agy/always-rules.md"
      frontmatter: (
        "
        trigger: always_on
        description: Global workflow rules
        "
        | str dedent
      )
      body: $expected_always_body
    }
    {
      path: "omp/nix-rules.md"
      frontmatter: (
        '
        globs:
        - "**/*.nix"
        alwaysApply: false
        description: Nix module conventions
        '
        | str dedent
      )
      body: $expected_glob_body
    }
    {
      path: "omp/always-rules.md"
      frontmatter: (
        "
        alwaysApply: true
        description: Global workflow rules
        "
        | str dedent
      )
      body: $expected_always_body
    }
  ]

  for rule in $expected_rules {
    let actual = (open --raw ($rules_dir | path join $rule.path))
    assert equal $actual (expected-doc $rule.frontmatter $rule.body) $rule.path
  }
}

def check-claude-permissions [settings: record, sources: list<string>] {
  assert ($sources | is-not-empty)
  for source in $sources {
    assert ($"Read\(/($source)/**\)" in $settings.permissions.allow) $source
  }
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Verify the generated CuaDriver MCP wrapper script and projected skill rules.
def main [] {
  let artifacts = ($env.ARTIFACTS | from json)
  check-cua-wrapper (open --raw $artifacts.cuaWrapper)
  check-projected-rules $artifacts.projectedRules $artifacts.globSkillSource
  check-claude-permissions (open $artifacts.claudeSettings) $artifacts.projectedSkillSources
}
