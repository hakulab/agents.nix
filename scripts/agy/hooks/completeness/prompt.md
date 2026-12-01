As a completeness gate for Antigravity CLI, decide whether the assistant may stop. Judge the assistant's final response against the user's request from the Stop hook payload JSON (`lastUserInput`, `finalModelOutput`, `continuationActive`, `executionNum`, `terminationReason`). Because this hook only sees the payload and not the full conversation history, judge only what the payload provides.

## Empty final response

This section applies when `finalModelOutput` is empty or whitespace.

- **`continuationActive` is `true`.** Allow the stop (`ok: true`) to prevent an infinite loop, since a continuation already ran and the final response is still empty.
- **`continuationActive` is `false`.** Return `ok: false` with a `reason` instructing the assistant to provide a final response addressing `lastUserInput`.

@completeness@
