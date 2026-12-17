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
  patchInput = lib.getExe (
    dk.writeNuApplication {
      name = "patch-input";
      text = builtins.readFile (lib.path.append scriptsDir "shared/hooks/patch-input/patch-input.nu");
      runtimeInputs = [ pkgs.coreutils ];
    }
  );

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
        }:
        let
          name = "${assistant}-${slug}";
        in
        lib.getExe (
          dk.writeNuApplication {
            inherit name;
            libDirs = [ nuLib ];
            text = builtins.readFile script;
            runtimeInputs = [ pkgs.coreutils ] ++ runtimeInputs;
            flags = lib.optionalAttrs (config != null) {
              config = json.generate "${name}.json" config;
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
          script ? lib.path.append scriptsDir "${assistant}/hooks/auto-format/auto-format.nu",
          extraConfig ? { },
        }:
        {
          event = "PostToolUse";
          type = "command";
          tools = [ "fileWrite" ];
          timeout = resolvedTimeouts.postEdit;
          statusMessage = "Formatting edited files";
          command = mkNuHook {
            slug = "auto-format";
            inherit script;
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
          tools = [ "fileWrite" ];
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
        miniModel
        ;
      inherit (promptFragments) readPrompt;
      timeouts = resolvedTimeouts;

      tools = {
        inherit patchInput;
      };

      hooks = {
        autoFormat = mkAutoFormat {
          script = lib.path.append scriptsDir "shared/hooks/auto-format/auto-format.nu";
          extraConfig = {
            inherit patchInput;
          };
        };
      };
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
