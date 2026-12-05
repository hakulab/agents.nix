# ==================================================================================================
# Codex Hooks
# ==================================================================================================

{
  lib,
  resolved,
  scriptsDir,
  hooksCfg,
  workmuxEnabled,
}:

let
  sharedHooks = resolved.mkHooks {
    assistant = "codex";
    toolClasses = {
      fileWrite = [
        "Edit"
        "Write"
        "^apply_patch$"
      ];
    };
  };

  compactContext = import ./compact-context.nix {
    inherit scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
  };

  installed = sharedHooks.install (
    lib.optional hooksCfg.autoFormat.enable sharedHooks.hooks.autoFormat
    ++ lib.optional hooksCfg.commentGate.enable sharedHooks.hooks.commentGate
    ++ lib.optional hooksCfg.compactContext.enable compactContext
  );

  mkCommandHook = command: [
    {
      hooks = [
        {
          type = "command";
          inherit command;
        }
      ];
    }
  ];

  # Mirror upstream resources/codex/hooks/workmux-status.json to avoid IFD.
  workmuxEvents = lib.optionalAttrs workmuxEnabled {
    SessionStart = [
      {
        matcher = "startup|resume|clear";
        hooks = [
          {
            type = "command";
            command = "workmux register-agent";
          }
        ];
      }
    ];

    UserPromptSubmit = mkCommandHook "workmux set-window-status working";
    PermissionRequest = mkCommandHook "workmux set-window-status waiting";
    PostToolUse = mkCommandHook "workmux set-window-status working";
    SubagentStart = mkCommandHook "workmux set-window-status working";
    SubagentStop = mkCommandHook "workmux set-window-status working";
    Stop = mkCommandHook "workmux set-window-status done";
  };
in
{
  events = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    workmuxEvents
  ];

  inherit (installed) dataFiles;
}
