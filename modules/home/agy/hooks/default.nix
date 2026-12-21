# ==================================================================================================
# Antigravity CLI Hooks
# ==================================================================================================

{
  pkgs,
  lib,
  resolved,
  scriptsDir,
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
      skillGateExtra = [
        "invoke_subagent"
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

  autoFormat = sharedHooks.mkAutoFormat { };

  # Antigravity CLI's PostToolUse ignores additionalContext, so commentGate runs on PreToolUse.
  commentGate = sharedHooks.mkCommentGate {
    event = "PreToolUse";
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

  skillGate = sharedHooks.mkSkillGate {
    configFile = resolved.skillGateConfigs.agy;
  };

  skillReload = {
    event = "PreInvocation";
    type = "command";
    timeout = sharedHooks.timeouts.tool;
    command = sharedHooks.mkNuHook {
      slug = "skill-reload";
      script = lib.path.append scriptsDir "agy/hooks/skill-gate/reload.nu";
      configFile = resolved.skillGateConfigs.agy;
    };
  };

  installed = sharedHooks.install [
    autoFormat
    skillGate
    skillReload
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

  groups =
    lib.optionalAttrs (managedEvents != { }) {
      agents-nix = managedEvents;
    }
    // {
      workmux = import ./workmux.nix;
    };

  hooksFile = json.generate "agy-hooks.json" groups;
in
{
  inherit groups;
  inherit (installed) dataFiles;

  homeFiles = lib.optionalAttrs (groups != { }) {
    ".gemini/config/hooks.json".source = hooksFile;
  };
}
