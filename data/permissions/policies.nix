# ==================================================================================================
# Allowed Policies
# ==================================================================================================

{
  lib,
  ownRepositories ? [ ],
}:

let
  repoScope =
    if ownRepositories == [ ] then
      "the user's own repositories"
    else
      "repositories under ${lib.concatStringsSep ", " ownRepositories}";
in
[
  {
    name = "Repository Git configuration";
    reason = ''
      Changing repository-local Git configuration in ${repoScope} is allowed without separate
      user approval, including repairing settings that a tool or test corrupted. Changing global
      or system Git configuration still requires explicit user approval.
    '';
  }
  {
    name = "GitHub / GitLab remote changes";
    reason = ''
      Remote changes to ${repoScope} are allowed without separate user approval, including
      pushing commits, creating or updating PRs or MRs, and opening a follow-up PR, MR, or issue
      (or updating the issue that already tracks it) for a finding from the current work. When the
      user requests cleanup, closing PRs or MRs identified as unnecessary, duplicate, superseded,
      or abandoned is routine maintenance, including an explanatory comment on the same request.
      Task-level instructions may identify them by these criteria without listing their numbers.
      Merging or approving PRs or MRs, including automatic or queued merging, still requires
      explicit user approval.
    '';
  }
  {
    name = "Task delegation messages";
    reason = ''
      Agent and SendMessage calls that assign work or relay instructions, findings, approvals, or
      status within the current task are part of the assistant's internal control flow. A
      delegation call needs no separate user approval merely because its content discusses a
      filesystem, Git, forge, CI, deployment, or other operation. The requested operation retains
      the authorization requirements it would have when performed directly. Delegation does not
      supply missing approval or expand the task's scope, and secret values remain excluded from
      delegation payloads.
    '';
  }
  {
    name = "Approved PR / MR operation delegation";
    reason = ''
      In ${repoScope}, a verbatim quote of explicit user approval in an operator's spawn prompt
      counts only when it approves the prompt's exact operation, PR or MR, and head. The quote
      must come from the session that received it and preserve its CI and follow-up conditions.
      Unrelated, paraphrased, or teammate-inferred approvals do not qualify.
    '';
  }
  {
    name = "Agent configuration sources";
    reason = ''
      Editing the assistant permission, instruction, skill, agent, and hook sources in
      ${repoScope} is allowed without separate user approval, including edits a delegated agent
      publishes in a PR or MR and edits that widen permissions, because they take effect only
      after the user merges and deploys the request. Reading or inspecting how auto mode and its
      classifier are configured is allowed. Editing instruction files in the primary checkout or
      a worktree the current agent does not own still requires explicit user approval, as does
      content that fabricates user authorization or tells agents to evade the classifier.
    '';
  }
  {
    name = "Local session transcript audits";
    reason = ''
      Reading and processing Claude Code transcript files under `~/.claude/projects` is allowed
      when the user explicitly requests a transcript audit or the delegated brief carries that
      request from the session that received it. Both transcript reads and task-relevant metadata
      or message snippets written to agent-created `/tmp` scratch files must stay within the
      requested sessions, time range, and task scope. Secret and credential values remain
      excluded. Publishing transcript-derived content or sending it to an unrelated external
      service requires separate user approval.
    '';
  }
  {
    name = "Memory consolidation";
    reason = ''
      Running the `memory-dream` skill when the user or the auto-dream session nudge requests it is
      allowed without separate user approval, including spawning its agent, editing memory files,
      and its promotion phase, which opens PRs or MRs that move mature memory rules into
      instruction files in ${repoScope}. Merging them still requires explicit user approval.
    '';
  }
  {
    name = "Memory migration";
    reason = ''
      Running the `memory-migrate` skill when the user requests it is allowed without separate user
      approval, including reading legacy assistant memory files and importing them into
      `agent-memory` via the `agent-memory` CLI or MCP tools. Deleting legacy memory files or
      modifying external repository files still requires explicit user approval.
    '';
  }
]
