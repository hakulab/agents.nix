# ==================================================================================================
# Shared Module Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness)
    assertionChecks
    check
    homeDirectory
    mkArtifactCheck
    mkEval
    sampleSkill
    throws
    ;
  inherit (harness.fixtures) mkHttpMcp;

  evalShared =
    cfg:
    mkEval {
      modules = [
        homeManagerModules.shared
        cfg
      ];
    };

  defaultCfg = evalShared { };
  defaultResolved = defaultCfg.agents.resolved;

  # ------------------------------------------------------------------------------------------------
  # Instructions and agent roles
  # ------------------------------------------------------------------------------------------------
  customRoleCfg = evalShared {
    agents = {
      instructions.extraSections = lib.trim ''
        ## Custom

        Extra guidance.
      '';

      roles.definitions = {
        reviewer.claude.color = "blue";
        custom-role = {
          description = ''
            Custom
            role.
          '';
          prompt = "  Be concise.  ";
          workload = "mini";
        };
      };
    };
  };

  disabledInstructionsCfg = evalShared {
    agents.instructions.enable = false;
  };

  customDisabledInstructionsCfg = evalShared {
    agents.instructions = {
      enable = false;
      extraSections = "Extra guidance.";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Providers and profiles
  # ------------------------------------------------------------------------------------------------
  profilesCfg = evalShared {
    agents = {
      models = {
        catalog = {
          claude-opus-5-5.channelId.gateway = "gw/claude-opus-5-5";
          gemini-4-neon.channelId.google = "google/gemini-4-neon";
        };
        workloadPolicy.claude.flagship = "max";
        familyApis.gemini = "openai-chat-completions";
      };

      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiUrls.anthropic-messages = "https://gw.example.test/anthropic";
        apiKeyFile = "/run/secrets/gw-default";
        clientApiKeyFiles.claude-code = "/run/secrets/gw-claude";
        caCertFile = "/run/secrets/gw-ca.pem";
        extraHeaders.x-tenant = "demo";
        channels = {
          gateway.family = "claude";
          google.family = "gemini";
        };
      };

      profiles.gw-claude = {
        provider = "my-gateway";
        family = "claude";
        channel = "gateway";
        clients = [ "claude-code" ];
      };
    };
  };

  profilesResolved = profilesCfg.agents.resolved;

  claudeProfiles = profilesResolved.resolveProfiles {
    nativeFamily = "claude";
    client = "claude-code";
  };

  # ------------------------------------------------------------------------------------------------
  # MCP
  # ------------------------------------------------------------------------------------------------
  mcpCfg = evalShared {
    agents.mcp = {
      disabledServers = [ "exa" ];
      presets = {
        github.enable = true;
        exa = {
          enable = true;
          apiKeyFile = "/run/secrets/exa-key";
        };
      };
      servers = {
        customHttp = mkHttpMcp "CustomHttp" "https://mcp.example.test/mcp" // {
          permissions = {
            allowTools = [ "list_items" ];
            gateTools = [
              {
                tool = "delete_item";
                reason = "Deletes remote state";
              }
            ];
          };
        };

        disabledServer = mkHttpMcp "DisabledServer" "https://disabled.example.test/mcp" // {
          enable = false;
          permissions.allowTools = [ "ping" ];
        };
      };
    };
  };

  duplicateNameCfg = evalShared {
    agents.mcp.servers = {
      primary = mkHttpMcp "Service" "https://primary.example.test/mcp";
      secondary = mkHttpMcp "Service" "https://secondary.example.test/mcp";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Hooks and model calls
  # ------------------------------------------------------------------------------------------------
  modelCallProvider = {
    baseUrl = "https://gateway.example.test";
    apiKeyFile = "/run/secrets/model-call-key";
    clientApiKeyFiles.claude-code = "/run/secrets/claude-model-call-key";
    caCertFile = "/run/secrets/gw-ca.pem";
    extraHeaders.x-provider = "gw";
    channels = {
      alpha.family = "gemini";
      beta.family = "gemini";
    };
  };

  disabledModelCallCfg = evalShared {
    agents = {
      modelCall.enable = false;
      skills.sources = {
        untrusted = sampleSkill;
        trusted = {
          source = sampleSkill;
          trustedScripts = [ "scripts/check.sh" ];
        };
      };
    };
  };

  enabledModelCallCfg = evalShared {
    agents = {
      providers.my-gw = modelCallProvider;
      modelCall = {
        enable = true;
        provider = "my-gw";
        channels = [ "beta" ];
        extraHeaders.x-env = "test";
      };
    };
  };

  inheritedProviderCfg = evalShared {
    agents = {
      providers.my-gw = modelCallProvider;
      modelCall = {
        enable = true;
        provider = "my-gw";
        baseUrl = lib.mkDefault "https://override.example.test";
      };
    };
  };

  toolClasses.fileWrite = [
    "Edit"
    "Write"
  ];

  enabledHooksFactory = enabledModelCallCfg.agents.resolved.mkHooks {
    assistant = "claude-code";
    inherit toolClasses;
  };

  # ------------------------------------------------------------------------------------------------
  # Projected skill rules
  # ------------------------------------------------------------------------------------------------
  globSkill = ./fixtures/skills/nix-rules;
  alwaysSkill = ./fixtures/skills/always-rules;
  onDemandSkill = ./fixtures/skills/manual-skill;

  projectedSkillSources = {
    nix-rules = globSkill;
    always-rules = alwaysSkill;
    manual-skill = onDemandSkill;
  };

  disabledProjectRulesCfg = evalShared {
    agents.skills = {
      projectRules = false;
      sources = projectedSkillSources;
    };
  };

  projectedRulesBundleCfg = mkEval {
    modules = [
      homeManagerModules.claude-code
      homeManagerModules.codex
      homeManagerModules.agy
      homeManagerModules.omp
      {
        agents = {
          claude-code.enable = true;
          codex.enable = true;
          agy.enable = true;
          omp.enable = true;
          skills.sources = projectedSkillSources;
        };
      }
    ];
  };

  # ------------------------------------------------------------------------------------------------
  # Out-of-store skills
  # ------------------------------------------------------------------------------------------------
  outOfStoreSkill = {
    source = "/runtime/skills/demo/";
    outOfStore = true;
    trustedScripts = [ "scripts/run.sh" ];
  };

  outOfStoreBundleCfg = mkEval {
    modules = [
      homeManagerModules.claude-code
      homeManagerModules.codex
      homeManagerModules.agy
      homeManagerModules.omp
      homeManagerModules.oxide-code
      {
        agents = {
          claude-code.enable = true;
          codex.enable = true;
          agy.enable = true;
          omp.enable = true;
          oxide-code.enable = true;
          skills.sources.runtime-skill = outOfStoreSkill;
        };
      }
    ];
  };

  mixedOutOfStoreCfg = evalShared {
    agents.skills.sources = {
      nix-rules = globSkill;
      runtime-skill = outOfStoreSkill;
    };
  };
in
{
  home-shared = check "home-shared" (
    [
      # --------------------------------------------------------------------------------------------
      # Instructions and agent roles
      # --------------------------------------------------------------------------------------------
      {
        name = "instructions render @docsDir@ without leftover placeholders";
        ok =
          let
            expectedDoc = "${defaultCfg.xdg.dataHome}/agents-nix/instructions/code-design.md";
          in
          lib.hasInfix expectedDoc defaultResolved.instructions
          && !(lib.hasInfix "@docsDir@" defaultResolved.instructions)
          && !(lib.hasInfix "@devkitSource@" defaultResolved.instructions);
      }
      {
        name = "disabling instructions omits bundled text and guides while preserving extraSections";
        ok =
          disabledInstructionsCfg.agents.resolved.instructions == ""
          && !lib.any (lib.hasPrefix "agents-nix/instructions/") (
            builtins.attrNames disabledInstructionsCfg.xdg.dataFile
          )
          && customDisabledInstructionsCfg.agents.resolved.instructions == "Extra guidance."
          && !lib.any (lib.hasPrefix "agents-nix/instructions/") (
            builtins.attrNames customDisabledInstructionsCfg.xdg.dataFile
          );
      }
      {
        name = "roles normalize multiline descriptions and preserve sibling defaults on partial override";
        ok =
          !(lib.hasInfix "\n" defaultResolved.agentRoles.architect.description)
          && customRoleCfg.agents.resolved.agentRoles.reviewer.claude.color == "blue"
          && customRoleCfg.agents.resolved.agentRoles.reviewer.claude.permissionMode == "plan"
          && customRoleCfg.agents.resolved.agentRoles.custom-role.description == "Custom role."
          && customRoleCfg.agents.resolved.agentRoles.custom-role.prompt == "Be concise.";
      }

      # --------------------------------------------------------------------------------------------
      # Providers and profiles
      # --------------------------------------------------------------------------------------------
      {
        name = "resolveProfiles filters by client, merges channelIds, and applies familyApis";
        ok =
          let
            codexProfiles = profilesResolved.resolveProfiles {
              nativeFamily = "gpt";
              client = "codex";
            };
          in
          claudeProfiles ? gw-claude
          && claudeProfiles.gw-claude.workloads.flagship.modelId == "gw/claude-opus-5-5"
          && claudeProfiles.gw-claude.workloads.flagship.effort == "max"
          && claudeProfiles.gw-claude.workloads.prose.modelId == "google/gemini-4-neon"
          && claudeProfiles.gw-claude.workloads.prose.api == "openai-chat-completions"
          && codexProfiles ? official
          && !(codexProfiles ? gw-claude);
      }
      {
        name = "mkEnvLines exports auth token, base URL, headers, CA cert, and tokenless extraEnvFiles";
        ok =
          let
            esc = lib.escapeShellArg;
            gwAuth = profilesResolved.anthropicProfiles.mkProfileAuth {
              client = "claude-code";
              caEnvVar = "NODE_EXTRA_CA_CERTS";
            } claudeProfiles.gw-claude;
            gwEnvLines = profilesResolved.anthropicProfiles.mkEnvLines { label = "claude"; } gwAuth;
            envFileOnlyLines = profilesResolved.anthropicProfiles.mkEnvLines { label = "claude"; } {
              type = "api-key";
              tokenFile = null;
              extraEnvFiles.CUSTOM_SECRET = "/run/secrets/custom-secret";
            };
          in
          gwAuth.tokenFile == "/run/secrets/gw-claude"
          && lib.any (lib.hasInfix "ANTHROPIC_AUTH_TOKEN") gwEnvLines
          && lib.any (lib.hasInfix "ANTHROPIC_BASE_URL=${esc "https://gw.example.test/anthropic"}") gwEnvLines
          && lib.any (lib.hasInfix "ANTHROPIC_CUSTOM_HEADERS=${esc "x-tenant: demo"}") gwEnvLines
          && lib.any (lib.hasInfix "NODE_EXTRA_CA_CERTS=${esc "/run/secrets/gw-ca.pem"}") gwEnvLines
          && lib.any (lib.hasInfix "__read_secret()") envFileOnlyLines
          && lib.any (lib.hasInfix "CUSTOM_SECRET=") envFileOnlyLines
          && !(lib.any (lib.hasInfix "ANTHROPIC_AUTH_TOKEN") envFileOnlyLines);
      }

      # --------------------------------------------------------------------------------------------
      # MCP
      # --------------------------------------------------------------------------------------------
      {
        name = "enabledServerNames removes globally disabled servers and folds only enabled permissions";
        ok =
          let
            mcp = mcpCfg.agents.resolved.mcp;
            mcpPermissions = mcpCfg.agents.resolved.permissions;
            selected = mcp.enabledServerNames;
          in
          !(lib.elem "exa" selected)
          && lib.elem "github" selected
          && lib.any (e: e.server == "customHttp" && e.tool == "list_items") mcpPermissions.mcpAllows
          && lib.any (e: e.server == "customHttp" && e.tool == "delete_item") mcpPermissions.mcpGates
          && !(lib.any (e: e.server == "disabledServer") mcpPermissions.mcpAllows);
      }
      {
        name = "enabledServerNames rejects duplicate displayNames";
        ok = throws duplicateNameCfg.agents.resolved.mcp.enabledServerNames;
      }

      # --------------------------------------------------------------------------------------------
      # Hooks and model calls
      # --------------------------------------------------------------------------------------------
      {
        name = "modelCall gates commentGate hook and prose-polish skill while trustedScripts restricts allowlist";
        ok =
          let
            disabledHooksFactory = disabledModelCallCfg.agents.resolved.mkHooks {
              assistant = "claude-code";
              inherit toolClasses;
            };
            sampleHooks = [
              {
                event = "PostToolUse";
                type = "command";
                tools = [ "fileWrite" ];
                command = "/bin/claude-code-auto-format";
              }
              {
                event = "PostToolUse";
                type = "command";
                tools = [ "fileWrite" ];
                usesModelCall = true;
                command = "/bin/claude-code-comment-gate";
              }
            ];
            disabledInstalled = disabledHooksFactory.install sampleHooks;
            enabledInstalled = enabledHooksFactory.install sampleHooks;
            disabledSkillScripts = disabledModelCallCfg.agents.resolved.mkSkillScriptPaths "${homeDirectory}/.claude/skills";
            enabledSkillScripts = enabledModelCallCfg.agents.resolved.mkSkillScriptPaths "${homeDirectory}/.claude/skills";
          in
          !(disabledInstalled.dataFiles ? "agents-nix/hooks/claude-code-comment-gate")
          && enabledInstalled.dataFiles ? "agents-nix/hooks/claude-code-comment-gate"
          && !(disabledModelCallCfg.agents.skills.sources ? prose-polish)
          && enabledModelCallCfg.agents.skills.sources ? prose-polish
          && disabledSkillScripts == [ "${homeDirectory}/.claude/skills/trusted/scripts/check.sh" ]
          && lib.elem "${homeDirectory}/.claude/skills/prose-polish/scripts/prose-polish" enabledSkillScripts;
      }
      {
        name = "modelCall.provider inherits endpoint, credentials, channels, headers, and allows overrides";
        ok =
          let
            enabled = enabledModelCallCfg.agents.modelCall;
            inherited = inheritedProviderCfg.agents.modelCall;
          in
          enabled.baseUrl == "https://gateway.example.test"
          && enabled.clientApiKeyFiles.claude-code == "/run/secrets/claude-model-call-key"
          && enabled.extraHeaders.x-provider == "gw"
          && enabled.extraHeaders.x-env == "test"
          && enabled.channels == [ "beta" ]
          &&
            inherited.channels == [
              "alpha"
              "beta"
            ]
          && inherited.baseUrl == "https://override.example.test";
      }

      # --------------------------------------------------------------------------------------------
      # Projected skill rules
      # --------------------------------------------------------------------------------------------
      {
        name = "projectRules defaults to true and gates projectedRules and projectedSkillSources";
        ok =
          defaultCfg.agents.skills.projectRules
          && defaultResolved.projectedRules == null
          && defaultResolved.projectedSkillSources == [ ]
          && projectedRulesBundleCfg.agents.resolved.projectedRules != null
          &&
            lib.sort (a: b: a < b) projectedRulesBundleCfg.agents.resolved.projectedSkillSources
            == lib.sort (a: b: a < b) [
              "${alwaysSkill}"
              "${globSkill}"
              "${onDemandSkill}"
            ]
          && disabledProjectRulesCfg.agents.resolved.projectedRules == null
          && disabledProjectRulesCfg.agents.resolved.projectedSkillSources == [ ];
      }
      {
        name = "projected rules link recursively into Claude Code, Antigravity, and OMP but not Codex";
        ok =
          let
            dirs = projectedRulesBundleCfg.agents.resolved.configDirs;
            rules = projectedRulesBundleCfg.agents.resolved.projectedRules;
            files = projectedRulesBundleCfg.home.file;
          in
          rules != null
          && files."${dirs.claude}/rules/agents-nix".source == "${rules}/claude"
          && files."${dirs.claude}/rules/agents-nix".recursive
          && files."${dirs.agy}/rules/agents-nix".source == "${rules}/agy"
          && files."${dirs.agy}/rules/agents-nix".recursive
          && files."${dirs.omp}/rules/agents-nix".source == "${rules}/omp"
          && files."${dirs.omp}/rules/agents-nix".recursive
          && !(files ? "${dirs.codex}/rules/agents-nix");
      }
      {
        name = "AGY permissions allow reading every projected skill source";
        ok =
          let
            sources = projectedRulesBundleCfg.agents.resolved.projectedSkillSources;
            agyAllows = projectedRulesBundleCfg.agents.agy.permissionSettings.permissions.allow;
          in
          sources != [ ] && lib.all (src: lib.elem "read_file(${src})" agyAllows) sources;
      }

      # --------------------------------------------------------------------------------------------
      # Out-of-store skills
      # --------------------------------------------------------------------------------------------
      {
        name = "outOfStore skills link files in recursive harnesses and directories in non-recursive harnesses";
        ok =
          let
            dirs = outOfStoreBundleCfg.agents.resolved.configDirs;
            files = outOfStoreBundleCfg.home.file;
            xdgFiles = outOfStoreBundleCfg.xdg.configFile;
            mkSymlink = outOfStoreBundleCfg.lib.file.mkOutOfStoreSymlink;
          in
          !(files ? "${dirs.claude}/skills/runtime-skill")
          &&
            files."${dirs.claude}/skills/runtime-skill/SKILL.md".source
            == mkSymlink "/runtime/skills/demo/SKILL.md"
          &&
            files."${dirs.claude}/skills/runtime-skill/scripts/run.sh".source
            == mkSymlink "/runtime/skills/demo/scripts/run.sh"
          && !(files ? "${dirs.omp}/skills/runtime-skill")
          &&
            files."${dirs.omp}/skills/runtime-skill/SKILL.md".source
            == mkSymlink "/runtime/skills/demo/SKILL.md"
          &&
            files."${dirs.omp}/skills/runtime-skill/scripts/run.sh".source
            == mkSymlink "/runtime/skills/demo/scripts/run.sh"
          && files."${dirs.codex}/skills/runtime-skill".source == mkSymlink "/runtime/skills/demo"
          && !files."${dirs.codex}/skills/runtime-skill".recursive
          && files."${dirs.agy}/skills/runtime-skill".source == mkSymlink "/runtime/skills/demo"
          && !files."${dirs.agy}/skills/runtime-skill".recursive
          && xdgFiles."ox/skills/runtime-skill".source == mkSymlink "/runtime/skills/demo"
          && !xdgFiles."ox/skills/runtime-skill".recursive;
      }
      {
        name = "outOfStore skills are excluded from rule projection while preserving trustedScripts permissions";
        ok =
          let
            resolved = outOfStoreBundleCfg.agents.resolved;
            scriptPaths = resolved.mkSkillScriptPaths "${homeDirectory}/.claude/skills";
            agyAllows = outOfStoreBundleCfg.agents.agy.permissionSettings.permissions.allow;
          in
          resolved.projectedRules == null
          && resolved.projectedSkillSources == [ ]
          && mixedOutOfStoreCfg.agents.resolved.projectedRules != null
          && mixedOutOfStoreCfg.agents.resolved.projectedSkillSources == [ "${globSkill}" ]
          && scriptPaths == [ "${homeDirectory}/.claude/skills/runtime-skill/scripts/run.sh" ]
          && lib.any (lib.hasInfix "runtime-skill/scripts/run.sh") agyAllows;
      }
    ]
    ++ assertionChecks { modules = [ homeManagerModules.shared ]; } [
      {
        name = "HTTP server without url fails module assertion";
        config.agents.mcp.servers.brokenHttp = {
          type = "http";
          url = null;
        };
        expected = "agents.mcp.servers.brokenHttp.url must be set";
      }
      {
        name = "modelCall rejects unknown provider";
        config.agents.modelCall = {
          enable = true;
          provider = "undeclared-provider";
        };
        expected = "undeclared provider 'undeclared-provider'";
      }
      {
        name = "modelCall rejects missing baseUrl";
        config.agents.modelCall.enable = true;
        expected = "agents.modelCall.baseUrl must be set";
      }
      {
        name = "outOfStore skill rejects relative string source";
        config.agents.skills.sources.bad-relative = {
          source = "relative/skill";
          outOfStore = true;
        };
        expected = "agents.skills.sources.bad-relative.source must be an absolute string path when outOfStore is true";
      }
      {
        name = "outOfStore skill rejects Nix path literal source";
        config.agents.skills.sources.bad-path = {
          source = globSkill;
          outOfStore = true;
        };
        expected = "agents.skills.sources.bad-path.source must be an absolute string path when outOfStore is true";
      }
      {
        name = "outOfStore skill rejects derivation source";
        config.agents.skills.sources.bad-derivation = {
          source = sampleSkill;
          outOfStore = true;
        };
        expected = "agents.skills.sources.bad-derivation.source must be an absolute string path when outOfStore is true";
      }
    ]
  );

  home-shared-artifacts = mkArtifactCheck {
    name = "shared";
    script = ./check-shared-artifacts.nu;

    artifacts = {
      projectedRules = projectedRulesBundleCfg.agents.resolved.projectedRules;
      globSkillSource = "${globSkill}";
      claudeSettings = projectedRulesBundleCfg.home.file.".claude/settings.json".source;
      projectedSkillSources = projectedRulesBundleCfg.agents.resolved.projectedSkillSources;
    };
  };
}
