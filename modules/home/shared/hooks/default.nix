# ==================================================================================================
# Shared Hooks Module
# ==================================================================================================

{
  self,
  devkitLib,
  agentsLib,
  promptFragments,
  scriptsDir,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents;
  inherit (cfg) resolved;
  dk = devkitLib.mkLib pkgs;
  selfPackages = self.packages.${pkgs.stdenv.hostPlatform.system};

  json = pkgs.formats.json { };

  fileFormatter = lib.getExe selfPackages.file-formatter;

  nuLib = lib.path.append scriptsDir "lib";

  resolvedTimeouts = {
    modelConnect = 5;
    modelCall = 90;
    postEdit = 120;
    tool = 10;
    modelMargin = 10;
  };

  modelIdFor = agentsLib.models.modelIdFor cfg.modelCall.channels;

  # ------------------------------------------------------------------------------------------------
  # Hook factory
  # ------------------------------------------------------------------------------------------------
  handlerFields = [
    "type"
    "command"
    "prompt"
    "timeout"
    "statusMessage"
    "async"
  ];

  # Codex trusts a hook by hashing its event, matcher, and handler, command included. Commands name
  # stable links, which each activation updates, so a rebuild that changes only a script keeps the
  # hook's hash.
  dataDir = "${config.xdg.dataHome}/agents-nix";

  mkHooks =
    {
      assistant,
      toolClasses,
      enableModelCall ? cfg.modelCall.enable,
      allowedHandlerFields ? handlerFields,
      flatEvents ? [ ],
    }:
    let
      mkNuHook =
        {
          slug,
          script,
          runtimeInputs ? [ ],
          config ? null,
          configFile ? null,
        }:
        let
          name = "${assistant}-${slug}";
          file = if config == null then configFile else json.generate "${name}.json" config;
        in
        lib.getExe (
          dk.writeNuApplication {
            inherit name;
            libDirs = [ nuLib ];
            text = builtins.readFile script;
            runtimeInputs = [ pkgs.coreutils ] ++ runtimeInputs;
            flags = lib.optionalAttrs (file != null) {
              config = file;
            };
          }
        );

      modelCall = cfg.modelCall.mkCall {
        inherit assistant;
      };

      miniModel = modelIdFor resolved.modelCatalog resolved.modelCatalog.defaults.gemini.mini;

      commentGateCheck = mkNuHook {
        slug = "comment-gate-check";
        script = lib.path.append scriptsDir "shared/hooks/comment-gate/check.nu";
        config = {
          inherit modelCall;
          model = miniModel;
          prompt = promptFragments.readPrompt (
            lib.path.append scriptsDir "shared/hooks/comment-gate/prompt.md"
          );
        };
      };

      mkCompletenessCheck =
        {
          model ? miniModel,
          prompt,
        }:
        mkNuHook {
          slug = "completeness-check";
          script = lib.path.append scriptsDir "shared/hooks/completeness/check.nu";
          config = {
            inherit modelCall model prompt;
          };
        };

      mkAutoFormat =
        {
          extraConfig ? { },
        }:
        {
          event = "PostToolUse";
          type = "command";
          tools = [
            "fileWrite"
          ];
          timeout = resolvedTimeouts.postEdit;
          statusMessage = "Formatting edited files";
          command = mkNuHook {
            slug = "auto-format";
            script = lib.path.append scriptsDir "${assistant}/hooks/auto-format/auto-format.nu";
            config = {
              inherit fileFormatter;
            }
            // extraConfig;
          };
        };

      mkCommentGate =
        {
          event ? "PostToolUse",
          extraConfig ? { },
        }:
        {
          inherit event;
          type = "command";
          tools = [
            "fileWrite"
          ];
          usesModelCall = true;
          timeout = resolvedTimeouts.modelCall + resolvedTimeouts.modelMargin;
          statusMessage = "Checking comments";
          command = mkNuHook {
            slug = "comment-gate";
            script = lib.path.append scriptsDir "${assistant}/hooks/comment-gate/comment-gate.nu";
            config = {
              inherit commentGateCheck;
            }
            // extraConfig;
          };
        };

      mkSkillGate =
        { configFile }:
        {
          event = "PreToolUse";
          type = "command";
          tools = [
            "fileWrite"
            "skillGateExtra"
          ];
          timeout = resolvedTimeouts.tool;
          statusMessage = "Checking required skills";
          command = mkNuHook {
            slug = "skill-gate";
            script = lib.path.append scriptsDir "${assistant}/hooks/skill-gate/skill-gate.nu";
            inherit configFile;
          };
        };

      mkMatcher =
        tools: lib.concatStringsSep "|" (lib.unique (lib.concatMap (tool: toolClasses.${tool}) tools));

      mkEntry =
        hook:
        let
          handler = lib.filterAttrs (name: _: lib.elem name allowedHandlerFields) hook;
        in
        if lib.elem hook.event flatEvents then
          handler
        else
          lib.optionalAttrs (hook ? matcher) { inherit (hook) matcher; }
          // lib.optionalAttrs (hook ? tools) { matcher = mkMatcher hook.tools; }
          // {
            hooks = [ handler ];
          };

      install =
        requested:
        let
          hooks = lib.filter (hook: (hook.usesModelCall or false) -> enableModelCall) requested;
          commandHooks = lib.filter (hook: hook.type == "command") hooks;
          link = hook: "agents-nix/hooks/${lib.unsafeDiscardStringContext (baseNameOf hook.command)}";
          linked = map (
            hook:
            if hook.type == "command" then
              hook
              // {
                command = "${dataDir}/hooks/${lib.unsafeDiscardStringContext (baseNameOf hook.command)}";
              }
            else
              hook
          ) hooks;
        in
        {
          events = lib.mapAttrs (_: map mkEntry) (lib.groupBy (hook: hook.event) linked);

          dataFiles = lib.listToAttrs (
            map (hook: lib.nameValuePair (link hook) { source = hook.command; }) commandHooks
          );
        };
    in
    {
      inherit
        install
        mkNuHook
        mkAutoFormat
        mkCommentGate
        mkCompletenessCheck
        mkSkillGate
        miniModel
        ;
      inherit (promptFragments) readPrompt;
      timeouts = resolvedTimeouts;
    };
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.resolved = {
    fileFormatter = lib.mkOption {
      type = lib.types.str;
      internal = true;
      readOnly = true;
    };

    mkHooks = lib.mkOption {
      type = lib.types.anything;
      internal = true;
      readOnly = true;
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.resolved = {
    inherit fileFormatter mkHooks;
  };
}
