# ==================================================================================================
# Antigravity CLI Hooks
# ==================================================================================================

{
  pkgs,
  lib,
  resolved,
  scriptsDir,
  workmuxEnabled,
}:

let
  json = pkgs.formats.json { };
  projectNotify = resolved.notify.mkProjectNotifyScript;

  sharedHooks = resolved.mkHooks {
    assistant = "agy";
    toolClasses = {
      fileWrite = [
        "write_file"
        "edit_file"
      ];
    };
    allowedHandlerFields = [
      "type"
      "command"
      "timeout"
    ];
    flatEvents = [
      "SessionStart"
      "PreInvocation"
      "PostInvocation"
      "Stop"
    ];
  };

  autoFormat = import ./auto-format.nix {
    inherit scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
    inherit (sharedHooks.tools) fileFormatter;
  };

  commentGate = import ./comment-gate.nix {
    inherit scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
    inherit (sharedHooks.tools) commentGateCheck;
  };

  completeness = import ./completeness.nix {
    inherit scriptsDir;
    inherit (sharedHooks)
      mkNuHook
      mkCompletenessCheck
      readPrompt
      timeouts
      ;
    model = sharedHooks.miniModel;
  };

  installed = sharedHooks.install [
    autoFormat
    commentGate
    completeness
  ];

  notifyEvents = import ./notify.nix {
    inherit projectNotify;
  };

  managedEvents = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    notifyEvents
  ];

  workmuxGroup = lib.optionalAttrs workmuxEnabled {
    workmux = import ./workmux.nix;
  };

  groups =
    lib.optionalAttrs (managedEvents != { }) {
      agents-nix = managedEvents;
    }
    // workmuxGroup;

  hooksFile = json.generate "agy-hooks.json" groups;
in
{
  inherit groups;
  inherit (installed) dataFiles;

  homeFiles = lib.optionalAttrs (groups != { }) {
    ".gemini/config/hooks.json".source = hooksFile;
  };
}
