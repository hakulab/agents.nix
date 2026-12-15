# ==================================================================================================
# Allowed MCP Tools
# ==================================================================================================

{
  agentMemory = import ./agent-memory.nix;
  atlassian = import ./atlassian.nix;
  deepwiki = import ./deepwiki.nix;
  exa = import ./exa.nix;
  github = import ./github.nix;
  gitlab = import ./gitlab.nix;
}
