#!/usr/bin/env nu

# ==================================================================================================
# Skill Gate Tests
# ==================================================================================================

use std/assert
use ./skill-gate.nu *

const CONFIG = {
  reloadPaths: ["/skills/nix/SKILL.md" "/guides/writing.md" "/skills/review/SKILL.md"]
  rules: [
    [glob path];
    ["**/*.nix" "/skills/nix/SKILL.md"]
    ["**/docs/**" "/guides/writing.md"]
  ]
}

const AGY_READ = {
  type: "PLANNER_RESPONSE"
  tool_calls: [
    {
      name: "read_file"
      args: {Path: '"/skills/nix/SKILL.md"'}
    }
  ]
}

const CLAUDE_READ = {
  type: "assistant"
  message: {
    content: [
      {
        type: "tool_use"
        name: "Read"
        id: "read-1"
        input: {file_path: "/skills/nix/SKILL.md"}
      }
    ]
  }
}

def transcript [entries: list]: nothing -> string {
  let file = (mktemp)
  $entries
  | each { to json --raw }
  | to text
  | save -f $file
  $file
}

def "test denies a fresh edit and lists only missing paths after reads" [] {
  let reason = (check-edit $CONFIG "flake.nix" "")
  assert str contains $reason "/skills/nix/SKILL.md"
  let file = (transcript [$AGY_READ])
  assert equal (check-edit $CONFIG "flake.nix" $file) null
  let partial = (check-edit $CONFIG "/project/docs/example.nix" $file)
  assert str contains $partial "/guides/writing.md"
  assert not ("/skills/nix/SKILL.md" in $partial)
}

def "test matches basenames and project paths with brace alternatives" [] {
  let config = {
    rules: [
      [glob path];
      ["*.md" "/guides/writing.md"]
      ["src/**/*.{ts,tsx}" "/skills/typescript/SKILL.md"]
    ]
  }
  let doc = ($env.PWD | path join "docs/readme.md")
  assert str contains (check-edit $config $doc "") "/guides/writing.md"
  for path in ["src/index.ts" "src/ui/app.tsx"] {
    let file = ($env.PWD | path join $path)
    assert str contains (check-edit $config $file "") "/skills/typescript/SKILL.md"
  }
  assert equal (check-edit $config "example/src/index.ts" "") null
}

def "test anchors root globs and matches character sets" [] {
  let config = {
    rules: [
      [glob path];
      ["/*.md" "/guides/writing.md"]
      ["config/[abc].json" "/guides/config.md"]
      ["settings/[a-c].json" "/guides/config.md"]
    ]
  }
  assert str contains (check-edit $config "notes.md" "") "/guides/writing.md"
  assert equal (check-edit $config "docs/notes.md" "") null
  assert str contains (check-edit $config "config/a.json" "") "/guides/config.md"
  assert equal (check-edit $config "config/d.json" "") null
  assert str contains (check-edit $config "settings/b.json" "") "/guides/config.md"
  assert equal (check-edit $config "settings/d.json" "") null
}

def "test allows files without a matching rule" [] {
  assert equal (check-edit $CONFIG "/project/script-nix" "") null
}

def "test invalidates reads at the latest checkpoint and permits reloading" [] {
  let checkpoint = {
    type: "CHECKPOINT"
    step_index: 8
  }
  let entries = [$AGY_READ $checkpoint $AGY_READ ($checkpoint | update step_index 12)]
  let file = (transcript $entries)
  assert str contains (check-edit $CONFIG "test.nix" $file) "/skills/nix/SKILL.md"
  assert equal (reload $CONFIG $file) {
    step_index: 12
    paths: ["/skills/nix/SKILL.md"]
  }
  assert equal (check-edit $CONFIG "test.nix" (transcript ($entries | append $AGY_READ))) null
}

def "test honors Claude Code compaction boundaries and summaries" [] {
  for boundary in [
    {
      type: "system"
      subtype: "compact_boundary"
    }
    {
      type: "user"
      isCompactSummary: true
      message: {content: "Read this file."}
    }
  ] {
    let before = (transcript [$CLAUDE_READ $boundary])
    let after = (transcript [$boundary $CLAUDE_READ])
    assert str contains (check-edit $CONFIG "test.nix" $before) "/skills/nix/SKILL.md"
    assert equal (check-edit $CONFIG "test.nix" $after) null
  }
}

def "test ignores malformed calls and failed reads" [] {
  let incomplete = ($AGY_READ | update tool_calls.0.args {})
  let failure = {
    type: "user"
    message: {
      content: [
        {
          type: "tool_result"
          tool_use_id: "read-1"
          is_error: true
        }
      ]
    }
  }
  let file = (transcript ["Read" $incomplete $CLAUDE_READ $failure])
  assert str contains (check-edit $CONFIG "test.nix" $file) "/skills/nix/SKILL.md"
}

def "test requires a review skill reference or assigned lens" [] {
  assert str contains (check-reviewer "No lens is required.") "review skill"
  for prompt in [
    "Pick a lens."
    "Assign a specific lens."
    "Review skill-gate changes."
    "Choose whichever lens you like."
    "Choose whatever lens you like."
    "Pick a random lens."
    "Use a suitable lens."
    "Any lens will do."
  ] {
    assert str contains (check-reviewer $prompt) "review skill" $prompt
  }
  for prompt in [
    "Use the review skill."
    "Read /skills/review/SKILL.md."
    "Lens: security"
    "Runtime lens. Review the changes."
    "Use the integration lens."
    "Use a style lens."
    "Review through the lens of security."
  ] {
    assert equal (check-reviewer $prompt) null $prompt
  }
}
