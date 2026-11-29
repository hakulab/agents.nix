# ==================================================================================================
# Antigravity CLI Hooks
# ==================================================================================================

{
  pkgs,
  lib,
  resolved,
  hooksCfg,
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
  };

  # Antigravity CLI's PostToolUse expects `{}` and ignores additionalContext, so commentGate runs
  # on PreToolUse where it can reject flagged comments with a reason.
  commentGate = sharedHooks.hooks.commentGate // {
    event = "PreToolUse";
  };

  installed = sharedHooks.install (
    lib.optional hooksCfg.autoFormat.enable sharedHooks.hooks.autoFormat
    ++ lib.optional hooksCfg.commentGate.enable commentGate
  );

  notifyEvents = lib.optionalAttrs hooksCfg.notify.enable {
    Stop = [
      {
        type = "command";
        command = "${projectNotify} --app agy --stdin 'Antigravity' 'Response complete' >/dev/null && printf '{}'";
      }
    ];
  };

  managedEvents = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    notifyEvents
    hooksCfg.extraEvents
  ];

  groups =
    lib.optionalAttrs (managedEvents != { }) {
      agents-nix = managedEvents;
    }
    // hooksCfg.extraGroups;

  hooksFile = json.generate "agy-hooks.json" groups;
in
{
  inherit groups;
  inherit (installed) dataFiles;

  homeFiles = lib.optionalAttrs (groups != { }) {
    ".gemini/config/hooks.json".source = hooksFile;
  };
}
