# ==================================================================================================
# Oxide Code Hooks
# ==================================================================================================

{
  lib,
  config,
  resolved,
  scriptsDir,
}:

let
  workmuxEnabled = config.agents.workmux.enable or false;

  sharedHooks = resolved.mkHooks {
    assistant = "oxide-code";
    toolClasses = {
      fileWrite = [
        "edit"
        "write"
      ];
    };
  };

  workmuxPromptWait = {
    event = "PromptWait";
    type = "command";
    command = sharedHooks.mkNuHook {
      slug = "workmux-prompt-wait";
      script = lib.path.append scriptsDir "oxide-code/hooks/workmux-prompt-wait/workmux-prompt-wait.nu";
    };
    timeout = sharedHooks.timeouts.tool;
  };

  installed = sharedHooks.install (
    [
      sharedHooks.hooks.autoFormat
      sharedHooks.hooks.commentGate
    ]
    ++ lib.optional workmuxEnabled workmuxPromptWait
  );

  sharedEntries = lib.concatLists (
    lib.mapAttrsToList (
      eventName: entries:
      lib.concatMap (
        entry:
        map (
          handler:
          {
            event = eventName;
            command = [ handler.command ];
          }
          // lib.optionalAttrs (entry ? matcher && entry.matcher != "") {
            matchers = lib.splitString "|" entry.matcher;
          }
          // lib.optionalAttrs (handler ? timeout) {
            timeout_ms = handler.timeout * 1000;
          }
        ) entry.hooks
      ) entries
    ) installed.events
  );

  workmuxEntries = lib.optionals workmuxEnabled [
    {
      event = "SessionStart";
      command = [
        "workmux"
        "register-agent"
      ];
    }
    {
      event = "UserPromptSubmit";
      command = [
        "workmux"
        "set-window-status"
        "working"
      ];
    }
    {
      event = "PostToolUse";
      command = [
        "workmux"
        "set-window-status"
        "working"
      ];
    }
    {
      event = "SubagentStop";
      command = [
        "workmux"
        "set-window-status"
        "working"
      ];
    }
    {
      event = "Stop";
      command = [
        "workmux"
        "set-window-status"
        "done"
      ];
    }
  ];
in
{
  entries = sharedEntries ++ workmuxEntries;
  inherit (installed) dataFiles;
}
