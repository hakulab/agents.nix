# ==================================================================================================
# Shared Module Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
}:

let
  inherit (harness)
    check
    throws
    evalHome
    homeDirectory
    sampleSkill
    ;

  defaultCfg = evalHome { };
  defaultResolved = defaultCfg.agents.resolved;

  # ------------------------------------------------------------------------------------------------
  # Instructions and agent roles
  # ------------------------------------------------------------------------------------------------
  customRoleCfg = evalHome {
    agents = {
      dataDir = "${homeDirectory}/.local/share/custom-agents";
      instructions = {
        extraSections = lib.trim ''
          ## Custom

          Extra guidance.
        '';
        docs."team.md" = "# Team guide\n";
      };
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

  disabledInstructionsCfg = evalHome {
    agents.instructions.enable = false;
  };

  customDisabledInstructionsCfg = evalHome {
    agents = {
      dataDir = "${homeDirectory}/custom-agents";
      instructions = {
        enable = false;
        baseText = "Custom instructions.";
        extraSections = "Extra guidance.";
        docs."team.md" = "# Team guide\n";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Providers, profiles, and Anthropic env generation
  # ------------------------------------------------------------------------------------------------
  profilesCfg = evalHome {
    agents = {
      models = {
        catalog = {
          "claude-opus-5-5".channelId.gateway = "gw/claude-opus-5-5";
          "claude-sonnet-5-5".channelId.gateway = "gw/claude-sonnet-5-5";
          "claude-haiku-5-5".channelId.gateway = "gw/claude-haiku-5-5";
          "gemini-4-neon".channelId.google = "google/gemini-4-neon";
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
        extraHeaders."x-tenant" = "demo";
        extraEnv.CLAUDE_CODE_ATTRIBUTION_HEADER = "0";
        channels = {
          gateway = {
            family = "claude";
            nativeWebSearch = false;
          };
          google = {
            family = "gemini";
            nativeWebSearch = false;
          };
        };
      };

      profiles = {
        gw-claude = {
          provider = "my-gateway";
          family = "claude";
          channel = "gateway";
          clients = [ "claude-code" ];
        };

        official-token = {
          provider = null;
          family = "claude";
          oauthTokenFile = "/run/secrets/claude-oauth";
          clients = [ "claude-code" ];
        };
      };
    };
  };

  profilesResolved = profilesCfg.agents.resolved;

  claudeProfiles = profilesResolved.resolveProfiles {
    nativeFamily = "claude";
    client = "claude-code";
  };

  # ------------------------------------------------------------------------------------------------
  # MCP guards and permissions
  # ------------------------------------------------------------------------------------------------
  mcpCfg = evalHome {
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
        customHttp = {
          type = "http";
          displayName = "CustomHttp";
          url = "https://mcp.example.test/mcp";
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

        disabledServer = {
          enable = false;
          type = "http";
          displayName = "DisabledServer";
          url = "https://disabled.example.test/mcp";
          permissions.allowTools = [ "ping" ];
        };
      };
    };
  };

  invalidHttpCfg = evalHome {
    agents.mcp.servers.brokenHttp = {
      type = "http";
      url = null;
    };
  };

  duplicateNameCfg = evalHome {
    agents.mcp.servers = {
      primary = {
        type = "http";
        displayName = "Service";
        url = "https://primary.example.test/mcp";
      };

      secondary = {
        type = "http";
        displayName = "Service";
        url = "https://secondary.example.test/mcp";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # modelCall, hooks, and trustedScripts
  # ------------------------------------------------------------------------------------------------
  disabledModelCallCfg = evalHome {
    agents = {
      modelCall.enable = false;
      skills = {
        targets.claude = true;
        sources = {
          untrusted = sampleSkill;
          trusted = {
            source = sampleSkill;
            trustedScripts = [ "scripts/check.sh" ];
          };
        };
      };
    };
  };

  enabledModelCallCfg = evalHome {
    agents = {
      providers.my-gw = {
        baseUrl = "https://gateway.example.test";
        apiKeyFile = "/run/secrets/model-call-key";
        clientApiKeyFiles.claude-code = "/run/secrets/claude-model-call-key";
        caCertFile = "/run/secrets/gw-ca.pem";
        extraHeaders."x-provider" = "gw";
        channels = {
          alpha.family = "gemini";
          beta.family = "gemini";
        };
      };

      modelCall = {
        enable = true;
        provider = "my-gw";
        channels = [ "beta" ];
        extraHeaders."x-env" = "test";
      };

      hooks.timeouts.modelMargin = 15;
      skills.targets.claude = true;
    };
  };

  inheritedProviderCfg = evalHome {
    agents = {
      providers.my-gw = {
        baseUrl = "https://gateway.example.test";
        apiKeyFile = "/run/secrets/model-call-key";
        channels = {
          alpha.family = "gemini";
          beta.family = "gemini";
        };
      };

      modelCall = {
        enable = true;
        provider = "my-gw";
        baseUrl = lib.mkDefault "https://override.example.test";
      };
    };
  };

  unknownProviderModelCallCfg = evalHome {
    agents.modelCall = {
      enable = true;
      provider = "undeclared-provider";
    };
  };

  missingBaseUrlCfg = evalHome {
    agents.modelCall.enable = true;
  };

  toolClasses.fileWrite = [
    "Edit"
    "Write"
  ];

  enabledHooksFactory = enabledModelCallCfg.agents.resolved.mkHooks {
    assistant = "claude-code";
    inherit toolClasses;
  };
in
check "home-shared" [
  # ------------------------------------------------------------------------------------------------
  # Instructions and agent roles
  # ------------------------------------------------------------------------------------------------
  {
    name = "instructions render @docsDir@ without leftover placeholders";
    ok =
      lib.hasInfix "${defaultCfg.agents.dataDir}/instructions/code-design.md" defaultResolved.instructions
      && !(lib.hasInfix "@docsDir@" defaultResolved.instructions)
      && !(lib.hasInfix "@devkitSource@" defaultResolved.instructions)
      && lib.all (a: a.assertion) defaultCfg.assertions;
  }
  {
    name = "disabling instructions omits bundled text and guides while preserving custom text";
    ok =
      let
        customText = customDisabledInstructionsCfg.agents.resolved.instructions;
      in
      disabledInstructionsCfg.agents.resolved.instructions == ""
      && !lib.any (lib.hasPrefix "agents-nix/instructions/") (
        builtins.attrNames disabledInstructionsCfg.xdg.dataFile
      )
      && customText == "Custom instructions.\n\nExtra guidance."
      && !lib.any (lib.hasPrefix "custom-agents/instructions/") (
        builtins.attrNames customDisabledInstructionsCfg.home.file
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

  # ------------------------------------------------------------------------------------------------
  # Providers, profiles, and mkEnvLines
  # ------------------------------------------------------------------------------------------------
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

  # ------------------------------------------------------------------------------------------------
  # MCP displayName, HTTP, and permission guards
  # ------------------------------------------------------------------------------------------------
  {
    name = "computeEnabledServers removes globally disabled servers and folds only enabled permissions";
    ok =
      let
        mcp = mcpCfg.agents.resolved.mcp;
        mcpPermissions = mcpCfg.agents.resolved.permissions;
        selected = mcp.computeEnabledServers {
          enabledServers = mcp.serverNames;
          inherit (mcp) disabledServers;
        };
      in
      !(lib.elem "exa" selected)
      && lib.elem "github" selected
      && lib.any (e: e.server == "customHttp" && e.tool == "list_items") mcpPermissions.mcpAllows
      && lib.any (e: e.server == "customHttp" && e.tool == "delete_item") mcpPermissions.mcpGates
      && !(lib.any (e: e.server == "disabledServer") mcpPermissions.mcpAllows)
      && lib.all (a: a.assertion) mcpCfg.assertions;
  }
  {
    name = "computeEnabledServers rejects duplicate displayNames and deduplicates canonical names";
    ok =
      let
        computeSelection = duplicateNameCfg.agents.resolved.mcp.computeEnabledServers;
        deduped = computeSelection {
          enabledServers = [
            "secondary"
            "primary"
            "primary"
            "unknown"
          ];
          disabledServers = [
            "secondary"
            "unknown"
          ];
        };
      in
      throws (computeSelection {
        enabledServers = [
          "primary"
          "secondary"
        ];
        disabledServers = [ ];
      })
      && deduped == [ "primary" ];
  }
  {
    name = "HTTP server without url fails module assertion";
    ok = throws invalidHttpCfg.assertions;
  }

  # ------------------------------------------------------------------------------------------------
  # modelCall inheritance, hooks gating, and trustedScripts
  # ------------------------------------------------------------------------------------------------
  {
    name = "modelCall gates commentGate hook and prose-polish skill while trustedScripts restricts allowlist";
    ok =
      let
        disabledHooksFactory = disabledModelCallCfg.agents.resolved.mkHooks {
          assistant = "claude-code";
          inherit toolClasses;
        };
        disabledInstalled = disabledHooksFactory.install [
          disabledHooksFactory.hooks.autoFormat
          disabledHooksFactory.hooks.commentGate
        ];
        enabledInstalled = enabledHooksFactory.install [
          enabledHooksFactory.hooks.autoFormat
          enabledHooksFactory.hooks.commentGate
        ];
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
      && enabled.extraHeaders."x-provider" == "gw"
      && enabled.extraHeaders."x-env" == "test"
      && enabled.channels == [ "beta" ]
      &&
        inherited.channels == [
          "alpha"
          "beta"
        ]
      && inherited.baseUrl == "https://override.example.test"
      && enabledHooksFactory.hooks.commentGate.timeout == 105
      && lib.all (a: a.assertion) enabledModelCallCfg.assertions
      && lib.all (a: a.assertion) inheritedProviderCfg.assertions;
  }
  {
    name = "modelCall rejects unknown provider and missing baseUrl";
    ok = throws unknownProviderModelCallCfg.assertions && throws missingBaseUrlCfg.assertions;
  }
]
