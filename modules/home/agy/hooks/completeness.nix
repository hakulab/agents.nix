# ==================================================================================================
# Antigravity CLI Completeness Hook
# ==================================================================================================

{
  scriptsDir,
  mkNuHook,
  timeouts,
  modelCall,
  model,
}:

{
  event = "Stop";
  type = "command";
  usesModelCall = true;
  timeout = timeouts.modelCall + timeouts.modelMargin;
  command = mkNuHook {
    slug = "completeness";
    script = scriptsDir + "/agy/hooks/completeness.nu";
    config = {
      inherit modelCall model;
      prompt = builtins.readFile (scriptsDir + "/agy/hooks/completeness-prompt.md");
    };
  };
}
