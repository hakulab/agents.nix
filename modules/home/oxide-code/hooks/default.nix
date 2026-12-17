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

  autoFormat = import ./auto-format.nix {
    inherit lib scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
    inherit (sharedHooks.tools) fileFormatter;
  };

  commentGate = import ./comment-gate.nix {
    inherit lib scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
    inherit (sharedHooks.tools) commentGateCheck;
  };

  workmux = import ./workmux.nix {
    inherit lib scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
  };

  installed = sharedHooks.install (
    [
      autoFormat
      commentGate
    ]
    ++ lib.optional workmuxEnabled workmux.promptWait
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
in
{
  entries = sharedEntries ++ lib.optionals workmuxEnabled workmux.entries;
  inherit (installed) dataFiles;
}
