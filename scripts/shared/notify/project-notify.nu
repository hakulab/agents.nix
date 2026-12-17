#!/usr/bin/env nu

# ==================================================================================================
# Project-Scoped Notification
# ==================================================================================================

const SCRIPT_DIR = path self "."
const DEFAULT_NOTIFY = ($SCRIPT_DIR | path join "notify.nu")

# --------------------------------------------------------------------------------------------------
# Payload helpers
# --------------------------------------------------------------------------------------------------

# Return true when `$value` is a Nushell record.
def is-record [value: any]: nothing -> bool {
  $value | describe | str starts-with "record"
}

# Parse a JSON string into a record, returning null when the input is empty or not a JSON object.
def parse-json-record [text: string]: nothing -> oneof<record, nothing> {
  if ($text | str trim | is-empty) {
    return null
  }

  # `from json` returns non-JSON text unchanged, so check the shape before reading a field.
  let parsed = try {
    $text | from json
  } catch {
    null
  }

  if (is-record $parsed) {
    $parsed
  } else {
    null
  }
}

# --------------------------------------------------------------------------------------------------
# Entry point
# --------------------------------------------------------------------------------------------------

# Notify with the title and message, prefixed by the project's directory name.
def main [
  title: string # Notification title
  message: string = "" # Notification body
  payload: string = "" # Event JSON whose cwd names the project in place of the working directory
  --notify: path # Wrapper-supplied command that shows the notification
  --app: string = "" # Assistant preset name forwarded to the notifier (e.g. claude, codex)
  --icon: string = "" # Custom icon path or name forwarded to the notifier
  --stdin # Read hook event JSON from stdin when payload is empty
] {
  mut project = ($env.PWD | path basename)

  let raw_payload = if ($payload | is-not-empty) {
    $payload
  } else if $stdin {
    try {
      ^cat
    } catch {
      ""
    }
  } else {
    ""
  }

  let parsed = (parse-json-record $raw_payload)
  if $parsed != null {
    let payload_cwd = ($parsed | get -o cwd | default "")
    if ($payload_cwd | is-not-empty) {
      $project = ($payload_cwd | path basename)
    }
  }

  let body = if ($message | is-not-empty) {
    $"[($project)] ($message)"
  } else {
    $"[($project)]"
  }

  mut args: list<string> = []
  if ($app | is-not-empty) {
    $args = ($args | append [--app $app])
  }
  if ($icon | is-not-empty) {
    $args = ($args | append [--icon $icon])
  }
  $args = ($args | append [$title $body])

  if $notify != null {
    ^$notify ...$args
  } else {
    ^$nu.current-exe $DEFAULT_NOTIFY ...$args
  }
}
