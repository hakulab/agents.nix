# ==================================================================================================
# Oxide Code Hooks
# ==================================================================================================

{
  lib,
  config,
  resolved,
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

  autoFormat = sharedHooks.mkAutoFormat { };

  commentGate = sharedHooks.mkCommentGate { };

  workmuxEntries = import ./workmux.nix;

  installed = sharedHooks.install [
    autoFormat
    commentGate
  ];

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
in
{
  entries = sharedEntries ++ lib.optionals workmuxEnabled workmuxEntries;
  inherit (installed) dataFiles;
}
