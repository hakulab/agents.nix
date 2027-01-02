---
name: agent-gc
description: >-
  Reclaim disk space and prune stale workspace paths across AI coding assistants
  (`agy`, `codex`, `claude`, `omp`) while preserving transcripts and token usage history. Use when
  assistant state directories grow large, to prune old tool outputs, screenshots, or scratch files,
  or to clean missing worktree paths from assistant configs.
---

# Agent Garbage Collection

Reclaim disk space from ephemeral assistant artifacts and prune missing local workspace entries while keeping transcripts, token usage history, and durable state intact.

## Preserve

Never delete or overwrite these paths:

- **Transcripts and token accounting**, used by `ccusage`, `token-monitor`, and `activity-report`:

  - `~/.claude/projects/**/*.jsonl`, including `subagents/*.jsonl`
  - `~/.codex/sessions/**/*.jsonl` and `~/.codex/archived_sessions/**/*.jsonl*`
  - `~/.gemini/{antigravity,antigravity-cli}/conversations/*.pb`, `brain/<id>/.system_generated/logs/transcript*.jsonl`, and `brain/<id>/*.md`
  - `~/.omp/agent/sessions/**/*.jsonl`

- **Durable state and databases**: `~/.local/share/agent-memory` and all `*.sqlite*` and `*.db*` files

- **Active sessions and external volumes**: anything modified within the last 24 hours and any path under `/Volumes/`, `/mnt/`, or `/media/`

## Measure

Size the heavy assistant directories first with `du -sh` across `~/.gemini/{antigravity,antigravity-cli}/brain`, `~/.claude/projects`, `~/.codex`, and `~/.omp`, then drill down into the largest subdirectories. Focus on high-ROI buckets and skip trivial caches under ~100 MB unless the user asks. Also inspect `trustedWorkspaces` in `~/.gemini/antigravity-cli/settings.json`, `[projects]` in `~/.codex/config.toml`, and `projects` in `~/.claude.json` for stale local workspace entries.

## Clean

Preview candidate deletions and stale entries with their counts and sizes before changing anything, then apply after confirmation.

### Ephemeral tool outputs, media, and scratch

Target items older than the requested retention window (default 30 days) and outside the 24-hour guard:

- `~/.gemini/{antigravity,antigravity-cli}/brain/<id>/`: Clean a conversation directory only when its newest file is older than the cutoff. Remove `.system_generated/steps/`, `.system_generated/tasks/`, `scratch/`, `.user_uploaded/`, and media files matching `*.png`, `*.jpg`, `*.jpeg`, `*.webp`, `*.gif`, `*.mp4`, `*.webm`, or `*.mov`, keeping `.md` artifacts and `transcript*.jsonl`.
- `~/.claude/projects/*/*/tool-results/`: Remove detached large tool outputs unread by `ccusage`.
- **Other large ephemeral directories**: Remove any other large tool-output or media directory surfaced during Measure that stays outside the Preserve invariants.

### Stale local workspace paths

Identify entries pointing to missing local directories while skipping `/Volumes/`, `/mnt/`, and `/media/`:

- **Trust and permission files**: Never edit assistant trust or permission state files directly, such as `trustedWorkspaces` in `~/.gemini/antigravity-cli/settings.json`. Give the user a self-contained dry-run and apply command with a `.bak` backup and atomic replace to run themselves.
- **Non-security project lists**: For `[projects."..."]` in `~/.codex/config.toml` and `projects` in `~/.claude.json`, preview missing local entries first, then prune with a `.bak` backup after confirmation while preserving comments and formatting in `~/.codex/config.toml`.

## Verify and report

Re-run `du -sh` on the cleaned directories and confirm that preserved paths remain intact. Report before-and-after sizes, counts and bytes removed, what was preserved, and any user-run command left for trust files.
