# ==================================================================================================
# Shared Instructions Module (agents.instructions)
# ==================================================================================================

{
  agentsLib,
  assetsDir,
  devkitOutPath,
  promptFragments,
}:

{
  config,
  lib,
  ...
}:

let
  cfg = config.agents;

  instructionsAssetsDir = assetsDir + "/instructions";
  docsAssetsDir = instructionsAssetsDir + "/docs";
  installedDocsDir = "${config.xdg.dataHome}/agents-nix/instructions";

  # ------------------------------------------------------------------------------------------------
  # Built-in documents
  # ------------------------------------------------------------------------------------------------
  defaultDocs = {
    "code-design.md" = promptFragments.readPrompt (docsAssetsDir + "/code-design.md");
    "delegation.md" = promptFragments.readPrompt (docsAssetsDir + "/delegation.md");
    "documentation.md" = promptFragments.readPrompt (docsAssetsDir + "/documentation.md");
    "editing-and-comments.md" = promptFragments.readPrompt (docsAssetsDir + "/editing-and-comments.md");
    "mcp-servers.md" = promptFragments.readPrompt (docsAssetsDir + "/mcp-servers.md");
    "terminals-and-workmux.md" = promptFragments.readPrompt (
      docsAssetsDir + "/terminals-and-workmux.md"
    );
    "verification-and-tests.md" = promptFragments.readPrompt (
      docsAssetsDir + "/verification-and-tests.md"
    );
    "writing.md" = promptFragments.readPrompt (docsAssetsDir + "/writing.md");
  };

  baseText =
    if cfg.instructions.enable then
      promptFragments.renderPrompt {
        "@devkitSource@" = devkitOutPath;
        "@docsDir@" = installedDocsDir;
      } (instructionsAssetsDir + "/instructions.md")
    else
      "";

  resolvedInstructions = agentsLib.prompts.joinSections [
    baseText
    cfg.instructions.extraSections
  ];
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents = {
    instructions = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Include the bundled instruction text and install companion guides";
      };

      extraSections = lib.mkOption {
        type = lib.types.lines;
        default = "";
        description = "Additional instruction sections appended after the bundled instructions";
      };
    };

    resolved.instructionPaths = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      internal = true;
      readOnly = true;
    };

    resolved.instructions = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      description = "Resolved cross-assistant instruction text combining bundled instructions and extraSections";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkMerge [
    {
      agents.resolved.instructions = resolvedInstructions;
      agents.resolved.instructionPaths = lib.optionalAttrs cfg.instructions.enable (
        lib.mapAttrs (name: _: "${installedDocsDir}/${name}") defaultDocs
      );
    }

    (lib.mkIf cfg.instructions.enable {
      xdg.dataFile = lib.mapAttrs' (
        name: text: lib.nameValuePair "agents-nix/instructions/${name}" { inherit text; }
      ) defaultDocs;
    })
  ];
}
