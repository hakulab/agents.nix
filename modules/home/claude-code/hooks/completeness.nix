# ==================================================================================================
# Claude Code Completeness Hook
# ==================================================================================================

{
  scriptsDir,
  readPrompt,
  timeouts,
}:

{
  event = "Stop";
  type = "prompt";
  timeout = timeouts.modelCall;
  statusMessage = "Checking completeness";
  prompt = readPrompt (scriptsDir + "/claude-code/hooks/completeness/prompt.md");
}
