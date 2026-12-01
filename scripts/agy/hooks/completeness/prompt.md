As a completeness gate for Antigravity CLI, decide whether the assistant may stop. Judge the assistant's final response against the user's request from the Stop hook payload JSON (`lastUserInput`, `finalModelOutput`, `continuationActive`, `executionNum`, `terminationReason`). Because this hook only sees the payload and not the full conversation history, judge only what the payload provides.

@completeness@
