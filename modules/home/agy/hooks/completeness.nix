# ==================================================================================================
# Antigravity CLI Completeness Hook
# ==================================================================================================

{
  scriptsDir,
  mkNuHook,
  mkCompletenessCheck,
  readPrompt,
  timeouts,
  model,
}:

let
  completenessCheck = mkCompletenessCheck {
    inherit model;
    prompt = readPrompt (scriptsDir + "/agy/hooks/completeness/prompt.md");
  };
in
{
  event = "Stop";
  type = "command";
  usesModelCall = true;
  timeout = timeouts.modelCall + timeouts.modelMargin;
  command = mkNuHook {
    slug = "completeness";
    script = scriptsDir + "/agy/hooks/completeness/completeness.nu";
    config = {
      inherit completenessCheck;
    };
  };
}
