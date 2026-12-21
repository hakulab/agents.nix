# ==================================================================================================
# Shared Skills Module (agents.skills)
# ==================================================================================================

{
  agentsLib,
  assetsDir,
  devkitLib,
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
  json = pkgs.formats.json { };
  modelIdFor = agentsLib.models.modelIdFor cfg.modelCall.channels;
  projectRulesScript = scriptsDir + "/skills/project-rules.nu";

  # ------------------------------------------------------------------------------------------------
  # Submodule types
  # ------------------------------------------------------------------------------------------------
  skillSourceSubmodule = lib.types.submodule {
    options = {
      source = lib.mkOption {
        type = lib.types.either lib.types.path lib.types.str;
        description = "Directory path or derivation providing the skill files";
      };

      trustedScripts = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Relative script paths inside this skill allowed to run without prompting";
      };

      outOfStore = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Link runtime paths outside the Nix store instead of copying at build time";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Built-in skills
  # ------------------------------------------------------------------------------------------------
  prosePolishSkill = import ./prose-polish.nix {
    inherit
      pkgs
      lib
      dk
      assetsDir
      ;
    inherit (resolved) modelCatalog;
    inherit modelIdFor promptFragments;
    modelCall = cfg.modelCall.mkCall {
      assistant = "prose-polish";
      timeout = 300;
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Skill normalization and installation
  # ------------------------------------------------------------------------------------------------
  normalizeSkillEntry =
    entry:
    if builtins.isAttrs entry && !(lib.isDerivation entry) && entry ? source then
      entry
    else
      {
        source = entry;
        trustedScripts = [ ];
        outOfStore = false;
      };

  normalizedSkills = lib.mapAttrs (_: normalizeSkillEntry) cfg.skills.sources;

  skillScripts = lib.concatLists (
    lib.mapAttrsToList (
      skill: entry: map (file: { inherit skill file; }) entry.trustedScripts
    ) normalizedSkills
  );

  mkSkillScriptPaths =
    skillsDir: map (script: "${skillsDir}/${script.skill}/${script.file}") skillScripts;

  mkSkillFiles =
    { directory, recursive }:
    lib.concatMapAttrs (
      name: entry:
      if !entry.outOfStore then
        {
          "${directory}/${name}" = {
            inherit (entry) source;
            inherit recursive;
          };
        }
      else
        let
          sourcePath = lib.removeSuffix "/" entry.source;
        in
        if !recursive then
          {
            "${directory}/${name}" = {
              source = config.lib.file.mkOutOfStoreSymlink sourcePath;
              recursive = false;
            };
          }
        else
          # Claude Code and OMP skip symlinked skill directories, and Home Manager's
          # recursive = true cannot traverse out-of-store paths at eval time, so link
          # SKILL.md and any trustedScripts into a real directory instead.
          builtins.listToAttrs (
            map (
              relPath:
              lib.nameValuePair "${directory}/${name}/${relPath}" {
                source = config.lib.file.mkOutOfStoreSymlink "${sourcePath}/${relPath}";
              }
            ) (lib.unique ([ "SKILL.md" ] ++ entry.trustedScripts))
          )
    ) normalizedSkills;

  # ------------------------------------------------------------------------------------------------
  # Rule projection
  # ------------------------------------------------------------------------------------------------
  storeSkills = lib.filterAttrs (_: entry: !entry.outOfStore) normalizedSkills;

  mkGate =
    directory:
    let
      skillsDir = "${directory}/skills";
    in
    {
      inherit skillsDir;
      reloadPaths =
        lib.attrValues resolved.instructionPaths
        ++ map (name: "${skillsDir}/${name}/SKILL.md") (lib.attrNames normalizedSkills);
      rules =
        lib.optional (normalizedSkills ? code-layout) {
          glob = "**/*";
          path = "${skillsDir}/code-layout/SKILL.md";
        }
        ++ lib.optionals cfg.instructions.enable [
          {
            glob = "**/*";
            path = resolved.instructionPaths."editing-and-comments.md";
          }
          {
            glob = "**/*.md";
            path = resolved.instructionPaths."writing.md";
          }
          {
            glob = "**/*.md";
            path = resolved.instructionPaths."documentation.md";
          }
        ];
    };

  skillsManifest = json.generate "skills-manifest.json" {
    skills = lib.mapAttrs (_: entry: "${entry.source}") storeSkills;
    gates = lib.mapAttrs (_: mkGate) { inherit (resolved.configDirs) agy claude; };
  };

  # A skill may be a derivation. Parse its YAML once when building the static hook configs and
  # projected rules, without importing a derivation during evaluation.
  projection = pkgs.runCommand "projected-skill-rules" { nativeBuildInputs = [ dk.nushell ]; } ''
    nu --no-config-file ${projectRulesScript} \
      --manifest ${skillsManifest} \
      --out "$out"
  '';

  projectedRules = if cfg.skills.projectRules && storeSkills != { } then projection else null;

  projectedSkillSources =
    if projectedRules != null then
      lib.unique (lib.mapAttrsToList (_: entry: "${entry.source}") storeSkills)
    else
      [ ];

  mkRuleFiles =
    { directory, harness }:
    lib.optionalAttrs (projectedRules != null) {
      "${directory}/rules/agents-nix" = {
        source = "${projectedRules}/${harness}";
        recursive = true;
      };
    };
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents = {
    skills = {
      sources = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.either (lib.types.either lib.types.path lib.types.str) skillSourceSubmodule
        );
        default = { };
        description = "Skill directories installed into enabled assistant targets";
      };

      projectRules = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Project always-on and glob-scoped skills into harness rule files";
      };
    };

    resolved = {
      mkSkillScriptPaths = lib.mkOption {
        type = lib.types.anything;
        internal = true;
        readOnly = true;
      };

      projectedRules = lib.mkOption {
        type = lib.types.nullOr lib.types.package;
        internal = true;
        readOnly = true;
      };

      projectedSkillSources = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        internal = true;
        readOnly = true;
      };

      skillGateConfigs = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        internal = true;
        readOnly = true;
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkMerge [
    {
      # --------------------------------------------------------------------------------------------
      # Assertions
      # --------------------------------------------------------------------------------------------
      assertions = lib.mapAttrsToList (name: entry: {
        assertion = entry.outOfStore -> (builtins.isString entry.source && lib.hasPrefix "/" entry.source);
        message = "agents.skills.sources.${name}.source must be an absolute string path when outOfStore is true";
      }) normalizedSkills;

      # --------------------------------------------------------------------------------------------
      # Shared configuration
      # --------------------------------------------------------------------------------------------
      agents = {
        skills.sources = lib.mkIf cfg.modelCall.enable {
          prose-polish = lib.mkDefault {
            source = prosePolishSkill;
            trustedScripts = prosePolishSkill.scripts;
          };
        };

        resolved = {
          inherit mkSkillScriptPaths projectedRules projectedSkillSources;
          skillGateConfigs = {
            agy = "${projection}/agy.json";
            claude = "${projection}/claude.json";
          };
        };
      };
    }

    (lib.mkIf (config.agents.claude-code.enable or false) {
      home.file =
        mkSkillFiles {
          directory = "${resolved.configDirs.claude}/skills";
          recursive = true;
        }
        // mkRuleFiles {
          directory = resolved.configDirs.claude;
          harness = "claude";
        };
    })

    (lib.mkIf (config.agents.codex.enable or false) {
      # Codex's rules/ directory holds Starlark execpolicy, so skill rules are not projected here.
      home.file = mkSkillFiles {
        directory = "${resolved.configDirs.codex}/skills";
        recursive = false;
      };
    })

    (lib.mkIf (config.agents.omp.enable or false) {
      home.file =
        mkSkillFiles {
          directory = "${resolved.configDirs.omp}/skills";
          recursive = true;
        }
        // mkRuleFiles {
          directory = resolved.configDirs.omp;
          harness = "omp";
        };
    })

    (lib.mkIf (config.agents.agy.enable or false) {
      home.file =
        mkSkillFiles {
          directory = "${resolved.configDirs.agy}/skills";
          recursive = false;
        }
        // mkRuleFiles {
          directory = resolved.configDirs.agy;
          harness = "agy";
        };
    })

    (lib.mkIf (config.agents.oxide-code.enable or false) {
      xdg.configFile = mkSkillFiles {
        directory = "ox/skills";
        recursive = false;
      };
    })
  ];
}
