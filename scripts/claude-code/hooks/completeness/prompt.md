As a completeness gate for Claude Code, decide whether the assistant may stop. Judge everything the assistant did since the user's last message, using the conversation above and the Stop hook input below, which provides `stop_hook_active` and (when present) the assistant's final message as `last_assistant_message`. The user's messages are the ones the user typed and, in a teammate's session, the team lead's messages. Stop hook feedback, task notifications, and other teammates' messages never count as the user's.

$ARGUMENTS

## Empty final response

This section applies only when the assistant's final response in the conversation above has no visible text. Do not infer an empty response from an omitted `last_assistant_message`, since Claude Code omits that field whenever the final block is non-text.

- **`stop_hook_active` is `true`.** Allow the stop (`ok: true`) to prevent an infinite loop, since the Stop hook already blocked once and the final response is still empty.
- **`stop_hook_active` is `false`.** Do not automatically allow the stop. Evaluate the response and conversation before the empty response against the Allow and Block criteria below.

@completeness@
