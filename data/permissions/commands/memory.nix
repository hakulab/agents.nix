# ==================================================================================================
# Allowed Commands - Memory
# ==================================================================================================

{
  readOnly = [
    "agent-memory dream --preflight --dry-run"
    "agent-memory list"
    "agent-memory read"
    "agent-memory resolve"
    "agent-memory search"
    "agent-memory status"
  ];

  mutating = [
    "agent-memory delete"
    "agent-memory dream --complete"
    "agent-memory dream --preflight"
    "agent-memory index"
    "agent-memory write"
  ];
}
