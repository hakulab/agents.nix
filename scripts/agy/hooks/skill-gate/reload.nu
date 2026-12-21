#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Skill Reload Reminder (PreInvocation)
# ==================================================================================================

use hooks/skill-gate.nu [reload]

def main [
  --config: path # Wrapper-supplied JSON with skill and guide rules
] {
  let input = (^cat | from json)
  if $input.invocationNum? != 0 { return }

  let checkpoint = (reload (open $config) $input.transcriptPath)
  if $checkpoint == null or ($checkpoint.paths | is-empty) { return }

  let state = ($input.artifactDirectoryPath | path join "scratch/.compact_state.json")
  if ($state | path exists) and (open $state).step_index >= $checkpoint.step_index { return }

  mkdir ($state | path dirname)
  {step_index: $checkpoint.step_index}
  | to json
  | save --force $state
  let paths = ($checkpoint.paths | str join (char nl))
  let message = $"Context was compacted. Reload these skills and guides:(char nl)($paths)"
  {injectSteps: [{systemMessage: {systemMessage: $message}}]} | to json --raw
}
