# ==================================================================================================
# Shared Module Rendered Artifact Assertions
# ==================================================================================================

use std/assert

# Verify the generated CuaDriver MCP wrapper script and projected skill rules.
def main [] {
  let artifacts = ($env.ARTIFACTS | from json)
  let wrapper = (open --raw $artifacts.cuaWrapper)

  assert ($wrapper | str contains 'export PATH="${PATH:+$PATH:}/opt/homebrew/bin:/usr/local/bin"')
  assert ($wrapper | str contains 'exec cua-driver mcp "$@"')

  let rules_dir = $artifacts.projectedRules
  let guide_path = ($artifacts.globSkillSource | path join "references/guide.md")
  let expected_glob_body = $"# Nix Rules\n\nFollow [the guide]\(($guide_path)#style\), keep [escape]\(../secret.md\) and [web]\(https://example.com\).\n\n```markdown\n[fenced]\(references/guide.md\)\n```\n"
  let expected_always_body = "# Global Rules\n\nVerify changes before finishing.\n"

  for harness in ["claude" "agy" "omp"] {
    let files = (ls ($rules_dir | path join $harness) | get name | path basename | sort)
    assert equal $files ["always-rules.md" "nix-rules.md"] $harness
  }

  let expected_claude_glob = $"---\npaths:\n- \"**/*.nix\"\n---\n\n($expected_glob_body)"
  let expected_agy_glob = $"---\ntrigger: glob\nglobs: \"**/*.nix\"\ndescription: Nix module conventions\n---\n\n($expected_glob_body)"
  let expected_agy_always = $"---\ntrigger: always_on\ndescription: Global workflow rules\n---\n\n($expected_always_body)"
  let expected_omp_glob = $"---\nglobs:\n- \"**/*.nix\"\nalwaysApply: false\ndescription: Nix module conventions\n---\n\n($expected_glob_body)"
  let expected_omp_always = $"---\nalwaysApply: true\ndescription: Global workflow rules\n---\n\n($expected_always_body)"

  assert equal (open --raw ($rules_dir | path join "claude/nix-rules.md")) $expected_claude_glob
  assert equal (open --raw ($rules_dir | path join "claude/always-rules.md")) $expected_always_body
  assert equal (open --raw ($rules_dir | path join "agy/nix-rules.md")) $expected_agy_glob
  assert equal (open --raw ($rules_dir | path join "agy/always-rules.md")) $expected_agy_always
  assert equal (open --raw ($rules_dir | path join "omp/nix-rules.md")) $expected_omp_glob
  assert equal (open --raw ($rules_dir | path join "omp/always-rules.md")) $expected_omp_always

  let claude_settings = (open $artifacts.claudeSettings)
  assert ($artifacts.projectedSkillSources | is-not-empty)
  for source in $artifacts.projectedSkillSources {
    assert ($"Read\(/($source)/**\)" in $claude_settings.permissions.allow) $source
  }
}
