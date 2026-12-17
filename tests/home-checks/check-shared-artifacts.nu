# ==================================================================================================
# Shared Module Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# --------------------------------------------------------------------------------------------------
# Artifact checks
# --------------------------------------------------------------------------------------------------

def parse-rule [path: path]: nothing -> record {
  let raw = open --raw $path
  if not ($raw | str starts-with "---\n") {
    return {
      frontmatter: null
      body: $raw
    }
  }

  let parts = $raw | str substring 4.. | split row "\n---\n"
  assert (($parts | length) >= 2) $"unterminated frontmatter in ($path)"
  {
    frontmatter: ($parts.0 | from yaml)
    body: ($parts | skip 1 | str join "\n---\n")
  }
}

def check-projected-rules [rules_dir: path, glob_skill_source: path] {
  for harness in ["claude" "agy" "omp"] {
    let files = (
      ls ($rules_dir | path join $harness)
      | get name
      | path basename
      | sort
    )
    assert equal $files ["always-rules.md" "nix-rules.md"] $harness
  }

  let claude_glob = parse-rule ($rules_dir | path join "claude/nix-rules.md")
  let claude_always = parse-rule ($rules_dir | path join "claude/always-rules.md")
  assert equal $claude_glob.frontmatter.paths ["**/*.nix"]
  assert equal $claude_always.frontmatter null

  let agy_glob = parse-rule ($rules_dir | path join "agy/nix-rules.md")
  let agy_always = parse-rule ($rules_dir | path join "agy/always-rules.md")
  assert equal $agy_glob.frontmatter.trigger "glob"
  assert equal $agy_glob.frontmatter.globs "**/*.nix"
  assert equal $agy_always.frontmatter.trigger "always_on"

  let omp_glob = parse-rule ($rules_dir | path join "omp/nix-rules.md")
  let omp_always = parse-rule ($rules_dir | path join "omp/always-rules.md")
  assert equal $omp_glob.frontmatter.globs ["**/*.nix"]
  assert equal $omp_glob.frontmatter.alwaysApply false
  assert equal $omp_always.frontmatter.alwaysApply true

  let guide_path = $glob_skill_source | path join "references/guide.md"
  assert ($claude_glob.body | str contains $"[the guide]\(($guide_path)#style\)")
  assert ($claude_glob.body | str contains "[escape](../secret.md)")
  assert ($claude_glob.body | str contains "[web](https://example.com)")
  assert ($claude_glob.body | str contains "[fenced](references/guide.md)")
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

# Verify the projected skill rules and Claude Code permission entries.
def main [] {
  let artifacts = $env.ARTIFACTS | from json
  check-projected-rules $artifacts.projectedRules $artifacts.globSkillSource
  check-claude-permissions (open $artifacts.claudeSettings) $artifacts.projectedSkillSources
}
