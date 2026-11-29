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

  notifyEvents = lib.optionalAttrs hooksCfg.notify.enable {
    Stop = [
      {
        type = "command";
        command = "${projectNotify} --app agy --stdin 'Antigravity' 'Response complete' >/dev/null && printf '{}'";
      }
    ];
  };

  managedEvents = lib.zipAttrsWith (_: lib.concatLists) [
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

  homeFiles = lib.optionalAttrs (groups != { }) {
    ".gemini/config/hooks.json".source = hooksFile;
  };
}
