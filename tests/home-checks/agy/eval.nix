# ==================================================================================================
# Antigravity CLI Home Manager Checks
# ==================================================================================================

{
  lib,
  harness,
  fixtures,
}:

let
  inherit (harness) check throws homeDirectory;

  inherit (fixtures)
    managedCfg
    extraHeadersCfg
    optedOutCfg
    customStatuslineModelCfg
    desktopEnabledCfg
    hooksWorkmuxCfg
    ;
in
check "home-agy" [
  # ------------------------------------------------------------------------------------------------
  # Profiles and MCP
  # ------------------------------------------------------------------------------------------------
  {
    name = "agy uses the runtime MCP wrapper, omits disabled servers, and selects native Gemini profiles";
    ok =
      let
        agyProfiles = builtins.attrNames managedCfg.agents.resolved.clientProfiles.agy;
      in
      managedCfg.programs.antigravity-cli.mcpServers == {
        Local.command = managedCfg.agents.resolved.mcp.servers.local.command;
        Remote.url = "https://example.test/mcp";
      }
      &&
        agyProfiles == [
          "ai-studio"
          "official"
        ]
      && !(managedCfg.home.file ? ".gemini/antigravity-cli/settings.json");
  }

  {
    name = "agy rejects provider extraHeaders with an eval-time assertion";
    ok = throws extraHeadersCfg.assertions;
  }

  # ------------------------------------------------------------------------------------------------
  # Subagents
  # ------------------------------------------------------------------------------------------------
  {
    name = "agy renders selected subagents with native model tiers and read-only tools";
    ok =
      let
        agyConfigDir = "${homeDirectory}/.gemini/config";
        researcher = managedCfg.home.file."${agyConfigDir}/agents/researcher.md".text;
        reviewer = managedCfg.home.file."${agyConfigDir}/agents/reviewer.md".text;
        defaultResearcher = optedOutCfg.home.file."${agyConfigDir}/agents/researcher.md".text;
        defaultImplementer = optedOutCfg.home.file."${agyConfigDir}/agents/implementer.md".text;

        expectedReviewerFrontmatter = lib.trim ''
          mainAgent: false
          model: pro
          excludeDefaultComponents: true
          inheritMcp: false
        '';

        expectedResearcherFrontmatter = lib.trim ''
          mainAgent: true
          model: inherit
          excludeDefaultComponents: true
          inheritCustomizations: false
          inheritMcp: false
        '';
      in
      lib.hasInfix expectedReviewerFrontmatter reviewer
      && lib.hasInfix ''tools: ["read_file","search_web"]'' reviewer
      && lib.hasInfix expectedResearcherFrontmatter researcher
      && lib.hasInfix ''tools: ["read_file"]'' researcher
      && lib.hasInfix managedCfg.agents.resolved.agentRoles.reviewer.prompt reviewer
      && !(managedCfg.home.file ? "${agyConfigDir}/agents/implementer.md")
      && lib.hasInfix "model: flash\n" defaultResearcher
      && lib.hasInfix ''tools: ["read_file","edit_file","write_file","run_command","manage_task","search_web"]'' defaultImplementer;
  }

  # ------------------------------------------------------------------------------------------------
  # Hooks and instructions
  # ------------------------------------------------------------------------------------------------
  {
    name = "workmux installs agy status hooks and extraInstructions appends to AGENTS.md";
    ok =
      let
        workmuxGroup = hooksWorkmuxCfg.agents.agy.hooks.extraGroups.workmux;
        firstCmd = entries: (builtins.head entries).command;
        agentsMd = hooksWorkmuxCfg.home.file.".gemini/AGENTS.md".text;
        hooksJson = builtins.fromJSON (
          builtins.unsafeDiscardStringContext
            hooksWorkmuxCfg.home.file.".gemini/config/hooks.json".source.value
        );
        stopHooks = hooksJson.agents-nix.Stop;
        completenessHook = lib.findFirst (
          h: lib.hasSuffix "/agy-completeness" (h.command or "")
        ) null stopHooks;
      in
      managedCfg.home.file ? ".gemini/config/hooks.json"
      && managedCfg.xdg.dataFile ? "agents-nix/hooks/agy-auto-format"
      && !(managedCfg.xdg.dataFile ? "agents-nix/hooks/agy-completeness")
      && hooksWorkmuxCfg.home.file ? ".gemini/config/hooks.json"
      && hooksWorkmuxCfg.xdg.dataFile ? "agents-nix/hooks/agy-comment-gate"
      && hooksWorkmuxCfg.xdg.dataFile ? "agents-nix/hooks/agy-completeness"
      && completenessHook != null
      && completenessHook.type == "command"
      && builtins.isInt completenessHook.timeout
      && !(completenessHook ? hooks)
      && lib.all (h: !(h ? hooks)) stopHooks
      && lib.hasInfix "workmux register-agent" (firstCmd workmuxGroup.SessionStart)
      && lib.hasInfix "printf '{}'" (firstCmd workmuxGroup.SessionStart)
      && lib.hasInfix "workmux set-window-status working" (firstCmd workmuxGroup.PreInvocation)
      && lib.hasInfix "workmux set-window-status done" (firstCmd workmuxGroup.Stop)
      && lib.hasInfix "Project guidance." agentsMd
      && lib.hasInfix "Antigravity-specific guidance." agentsMd;
  }

  # ------------------------------------------------------------------------------------------------
  # Statusline
  # ------------------------------------------------------------------------------------------------
  {
    name = "agy enables statusline with catalog models by default and honors opt-out";
    ok =
      let
        models = managedCfg.programs.statusline.settings.models;
        expectedName = managedCfg.agents.resolved.modelCatalog.models.gemini-4-hydrogen.name;
      in
      managedCfg.programs.statusline.enable
      && models.gemini-4-hydrogen == expectedName
      && models."gemini/gemini-4-hydrogen" == expectedName
      && !optedOutCfg.programs.statusline.enable;
  }

  {
    name = "setting custom statusline models alongside agy preserves catalog entries";
    ok =
      let
        models = customStatuslineModelCfg.programs.statusline.settings.models;
        catalog = customStatuslineModelCfg.agents.resolved.modelCatalog.models;
      in
      models.custom == "Custom" && models.gemini-4-neon == catalog.gemini-4-neon.name;
  }

  # ------------------------------------------------------------------------------------------------
  # Desktop activation
  # ------------------------------------------------------------------------------------------------
  {
    name = "agy desktop activation is wired when enabled and omitted when disabled";
    ok =
      desktopEnabledCfg.home.activation ? agyMutableConfig
      && !(optedOutCfg.home.activation ? agyMutableConfig);
  }
]
