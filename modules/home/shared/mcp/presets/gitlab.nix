# ==================================================================================================
# GitLab MCP Server Preset
# ==================================================================================================

{
  self,
  agentsLib,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  p = config.agents.mcp.presets.gitlab;
  selfPackages = self.packages.${pkgs.stdenv.hostPlatform.system};
  esc = lib.escapeShellArg;

  glabBin = lib.getExe pkgs.glab;
  mcpServerGitlab = pkgs.mcp-server-gitlab or selfPackages.mcp-server-gitlab;

  fallbackBranch = lib.optionalString (p.fallbackTokenFile != null) ''
    elif [[ -f ${esc p.fallbackTokenFile} ]]; then
      export GITLAB_PERSONAL_ACCESS_TOKEN="$(cat ${esc p.fallbackTokenFile})"
      ${lib.optionalString (p.fallbackApiUrl != null) "export GITLAB_API_URL=${esc p.fallbackApiUrl}"}
  '';
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.mcp.presets.gitlab = {
    enable = lib.mkEnableOption "GitLab MCP server preset";

    fallbackTokenFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Runtime file path to a fallback GitLab token when glab is not configured";
    };

    fallbackApiUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Fallback GitLab API v4 URL paired with fallbackTokenFile";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.mcp.servers = lib.mkIf p.enable {
    gitlab = {
      displayName = lib.mkDefault agentsLib.mcp.presetDisplayNames.gitlab;
      type = lib.mkDefault "stdio";
      command = lib.mkDefault [ (lib.getExe mcpServerGitlab) ];
      envVars.GITLAB_TOOLSETS = lib.mkDefault (
        lib.concatStringsSep "," [
          "branches"
          "issues"
          "labels"
          "merge_requests"
          "pipelines"
          "projects"
          "repositories"
        ]
      );
      setup = lib.mkDefault ''
        if host=$(${esc glabBin} config get host 2>/dev/null) \
          && [[ -n "$host" ]] \
          && token=$(${esc glabBin} config get token --host "$host" 2>/dev/null) \
          && [[ -n "$token" ]]; then
          export GITLAB_PERSONAL_ACCESS_TOKEN="$token"
          export GITLAB_API_URL="https://''${host}/api/v4"
        ${fallbackBranch}
        fi
      '';
    };
  };
}
