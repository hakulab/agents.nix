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
    hooksWorkmuxCfg
    ;
in
check "home-agy" [
  {
    name = "agy renders selected subagents with native model tiers and read-only tools";
    ok =
      let
        agyConfigDir = "${homeDirectory}/.gemini/config";
        researcher = managedCfg.home.file."${agyConfigDir}/agents/researcher.md".text;
        reviewer = managedCfg.home.file."${agyConfigDir}/agents/reviewer.md".text;
        defaultResearcher = optedOutCfg.home.file."${agyConfigDir}/agents/researcher.md".text;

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
      && lib.hasInfix ''tools: ["view_file","search_web","read_url_content"]'' reviewer
      && lib.hasInfix expectedResearcherFrontmatter researcher
      && lib.hasInfix ''tools: ["view_file"]'' researcher
      && lib.hasInfix managedCfg.agents.resolved.agentRoles.reviewer.prompt reviewer
      && !(managedCfg.home.file ? "${agyConfigDir}/agents/implementer.md")
      && lib.hasInfix "model: flash\n" defaultResearcher;
  }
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
  {
<<<<<<< HEAD
    name = "workmux installs agy status hooks and extraInstructions appends to AGENTS.md";
=======
    name = "agy uses the managed CLI for ACP by default";
    ok = managedCfg.agents.acp.agyAdapter.executable == "${managedCfg.home.profileDirectory}/bin/agy";
  }
  {
    name = "agy installs one fallback ACP executable alongside the legacy Gemini CLI";
    ok =
      fallbackCfg.agents.acp.agyAdapter.executable == null
      && builtins.length (agyPackages fallbackCfg) == 1;
  }
  {
    name = "agy skips the fallback package when ACP uses an existing executable";
    ok = agyPackages explicitExecutableCfg == [ ];
  }
  {
    name = "agy keeps the managed CLI installed when ACP registration is disabled";
    ok = lib.elem optedOutCfg.programs.antigravity-cli.package optedOutCfg.home.packages;
  }
  {
    name = "agy skips the fallback package when programs.antigravity-cli already provides agy";
    ok =
      nativeAgyAcpCfg.agents.acp.agyAdapter.executable == null
      && builtins.length (agyPackages nativeAgyAcpCfg) == 1;
  }

  # ------------------------------------------------------------------------------------------------
  # Hooks, Workmux integration, and extraInstructions
  # ------------------------------------------------------------------------------------------------
  {
    name = "agy installs hooks.json, workmux status hooks, and extraInstructions";
    ok =
      let
        workmuxGroup = hooksWorkmuxCfg.agents.agy.hooks.extraGroups.workmux;
        firstCmd = entries: (builtins.head entries).command;
        agentsMd = hooksWorkmuxCfg.home.file.".gemini/AGENTS.md".text;
      in
      managedCfg.home.file ? ".gemini/config/hooks.json"
      && managedCfg.xdg.dataFile ? "agents-nix/hooks/agy-auto-format"
      && hooksWorkmuxCfg.home.file ? ".gemini/config/hooks.json"
      && lib.hasInfix "workmux register-agent" (firstCmd workmuxGroup.SessionStart)
      && lib.hasInfix "printf '{}'" (firstCmd workmuxGroup.SessionStart)
      && lib.hasInfix "workmux set-window-status working" (firstCmd workmuxGroup.PreInvocation)
      && lib.hasInfix "workmux set-window-status done" (firstCmd workmuxGroup.Stop)
      && lib.hasInfix "Project guidance." agentsMd
      && lib.hasInfix "Antigravity-specific guidance." agentsMd;
  }
]
