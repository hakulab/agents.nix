# ==================================================================================================
# Model Call, Hooks, and Skills Evaluation Checks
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

  disabledCfg = evalHome {
    agents = {
      modelCall.enable = false;
      skills = {
        targets = {
          claude = true;
          codex = true;
          omp = true;
        };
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

  enabledCfg = evalHome {
    agents = {
      models.catalog."gemini-4-hydrogen".channelId = {
        alpha = "alpha/gemini-4-hydrogen";
        beta = "beta/gemini-4-hydrogen";
      };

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

      hooks = {
        commentGate.model = "custom/comment-gate-model";
        timeouts.modelMargin = 15;
      };

      skills = {
        prosePolish.model = "custom/prose-model";
        targets.claude = true;
      };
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

  defaultCommentGateCfg = evalHome {
    agents = {
      models.catalog."gemini-4-hydrogen".channelId = {
        alpha = "alpha/gemini-4-hydrogen";
        beta = "beta/gemini-4-hydrogen";
      };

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

  toolClasses = {
    fileWrite = [
      "Edit"
      "Write"
    ];
  };

  disabledHooksFactory = disabledCfg.agents.resolved.mkHooks {
    assistant = "claude-code";
    inherit toolClasses;
  };

  disabledInstalled = disabledHooksFactory.install [
    disabledHooksFactory.hooks.autoFormat
    disabledHooksFactory.hooks.commentGate
    disabledHooksFactory.hooks.completeness
  ];

  enabledHooksFactory = enabledCfg.agents.resolved.mkHooks {
    assistant = "claude-code";
    inherit toolClasses;
  };

  defaultCommentGateHooksFactory = defaultCommentGateCfg.agents.resolved.mkHooks {
    assistant = "claude-code";
    inherit toolClasses;
  };

  enabledInstalled = enabledHooksFactory.install [
    enabledHooksFactory.hooks.autoFormat
    enabledHooksFactory.hooks.commentGate
    enabledHooksFactory.hooks.completeness
  ];

  disabledSkillScripts = disabledCfg.agents.resolved.mkSkillScriptPaths "${homeDirectory}/.claude/skills";
  enabledSkillScripts = enabledCfg.agents.resolved.mkSkillScriptPaths "${homeDirectory}/.claude/skills";

  hasHookCommand =
    command: entries:
    lib.any (entry: lib.any (hook: (hook.command or "") == command) (entry.hooks or [ ])) entries;
in
check "home-shared-hooks-skills" [
  # ------------------------------------------------------------------------------------------------
  # modelCall gating for hooks
  # ------------------------------------------------------------------------------------------------
  {
    name = "disabled modelCall filters out commentGate while keeping autoFormat and completeness";
    ok =
      hasHookCommand "${disabledCfg.agents.dataDir}/hooks/claude-code-auto-format" disabledInstalled.events.PostToolUse
      && !(hasHookCommand "${disabledCfg.agents.dataDir}/hooks/claude-code-comment-gate" disabledInstalled.events.PostToolUse)
      && disabledInstalled.events ? Stop
      && disabledInstalled.dataFiles ? "agents-nix/hooks/claude-code-auto-format"
      && !(disabledInstalled.dataFiles ? "agents-nix/hooks/claude-code-comment-gate");
  }
  {
    name = "enabled modelCall installs both autoFormat and commentGate with stable hook links";
    ok =
      hasHookCommand "${enabledCfg.agents.dataDir}/hooks/claude-code-auto-format" enabledInstalled.events.PostToolUse
      && hasHookCommand "${enabledCfg.agents.dataDir}/hooks/claude-code-comment-gate" enabledInstalled.events.PostToolUse
      && enabledInstalled.dataFiles ? "agents-nix/hooks/claude-code-auto-format"
      && enabledInstalled.dataFiles ? "agents-nix/hooks/claude-code-comment-gate";
  }
  {
    name = "modelCall.provider inherits endpoint, credentials, channels, headers, and allows overrides";
    ok =
      enabledCfg.agents.modelCall.baseUrl == "https://gateway.example.test"
      && enabledCfg.agents.modelCall.apiKeyFile == "/run/secrets/model-call-key"
      && enabledCfg.agents.modelCall.clientApiKeyFiles.claude-code == "/run/secrets/claude-model-call-key"
      && enabledCfg.agents.modelCall.caCertFile == "/run/secrets/gw-ca.pem"
      && enabledCfg.agents.modelCall.extraHeaders."x-provider" == "gw"
      && enabledCfg.agents.modelCall.extraHeaders."x-env" == "test"
      && enabledCfg.agents.modelCall.channels == [ "beta" ]
      &&
        inheritedProviderCfg.agents.modelCall.channels == [
          "alpha"
          "beta"
        ]
      && inheritedProviderCfg.agents.modelCall.baseUrl == "https://override.example.test"
      && enabledCfg.agents.hooks.commentGate.model == "custom/comment-gate-model"
      &&
        enabledHooksFactory.hooks.commentGate.command
        != defaultCommentGateHooksFactory.hooks.commentGate.command
      && enabledHooksFactory.hooks.commentGate.timeout == 105
      && lib.all (a: a.assertion) inheritedProviderCfg.assertions
      && throws unknownProviderModelCallCfg.assertions;
  }
  {
    name = "enabled modelCall without baseUrl fails module assertion";
    ok = throws missingBaseUrlCfg.assertions;
  }

  # ------------------------------------------------------------------------------------------------
  # Skills installation and trustedScripts supply-chain guard
  # ------------------------------------------------------------------------------------------------
  {
    name = "disabled modelCall omits prose-polish skill";
    ok = !(disabledCfg.agents.skills.sources ? prose-polish);
  }
  {
    name = "enabled modelCall auto-registers prose-polish skill and its trusted script";
    ok =
      enabledCfg.agents.skills.sources ? prose-polish
      && enabledCfg.agents.skills.prosePolish.model == "custom/prose-model"
      && enabledCfg.agents.modelCall.channels == [ "beta" ]
      && lib.elem "${homeDirectory}/.claude/skills/prose-polish/scripts/prose-polish" enabledSkillScripts
      && lib.all (a: a.assertion) enabledCfg.assertions;
  }
  {
    name = "only skills declaring trustedScripts contribute script-allowlist paths";
    ok = disabledSkillScripts == [ "${homeDirectory}/.claude/skills/trusted/scripts/check.sh" ];
  }
  {
    name = "skills install into enabled claude, codex, and omp targets with expected recursion";
    ok =
      disabledCfg.home.file."${homeDirectory}/.claude/skills/trusted".recursive
      && disabledCfg.home.file."${homeDirectory}/.omp/agent/skills/trusted".recursive
      && !disabledCfg.home.file."${homeDirectory}/.codex/skills/trusted".recursive;
  }
]
