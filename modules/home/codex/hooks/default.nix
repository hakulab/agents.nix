# ==================================================================================================
# Codex Hooks
# ==================================================================================================

{
  lib,
  resolved,
  scriptsDir,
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

  patchInput = sharedHooks.mkNuHook {
    slug = "patch-input";
    script = lib.path.append scriptsDir "codex/hooks/patch-input/patch-input.nu";
  };

  autoFormat = sharedHooks.mkAutoFormat {
    extraConfig = {
      inherit patchInput;
    };
  };

  commentGate = sharedHooks.mkCommentGate {
    extraConfig = {
      inherit patchInput;
    };
  };

  compactContext = import ./compact-context.nix {
    inherit scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
  };

  installed = sharedHooks.install [
    autoFormat
    commentGate
    compactContext
  ];

  workmuxEvents = import ./workmux.nix;

  agentMemoryEvents = import ./agent-memory.nix {
    inherit (sharedHooks) timeouts;
  };
in
{
  events = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    workmuxEvents
    agentMemoryEvents
  ];

  inherit (installed) dataFiles;
}
