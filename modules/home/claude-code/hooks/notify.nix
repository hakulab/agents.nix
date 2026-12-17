# ==================================================================================================
# Claude Code Notification Hooks
# ==================================================================================================

{
  lib,
  scriptsDir,
  mkNuHook,
  projectNotify,
}:

{
  stop = {
    event = "Stop";
    type = "command";
    timeout = 15;
    command = mkNuHook {
      slug = "stop-notify";
      script = lib.path.append scriptsDir "claude-code/hooks/notify/stop-notify.nu";
      config = {
        inherit projectNotify;
      };
    };
  };

  events = {
    PermissionRequest = [
      {
        matcher = "AskUserQuestion";
        hooks = [
          {
            type = "command";
            command = "${projectNotify} --app claude --stdin 'Claude Code' 'Question asked'";
          }
        ];
      }
    ];
  };
}
