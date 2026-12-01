# ==================================================================================================
# Antigravity CLI Auto-Format Hook
# ==================================================================================================

{
  scriptsDir,
  mkNuHook,
  fileFormatter,
  timeouts,
}:

{
  event = "PostToolUse";
  type = "command";
  tools = [ "fileWrite" ];
  timeout = timeouts.postEdit;
  command = mkNuHook {
    slug = "auto-format";
    script = scriptsDir + "/agy/hooks/auto-format/auto-format.nu";
    config = {
      inherit fileFormatter;
    };
  };
}
