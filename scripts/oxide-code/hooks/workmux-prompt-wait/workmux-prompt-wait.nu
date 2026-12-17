#!/usr/bin/env nu

# ==================================================================================================
# Workmux PromptWait Hook (Oxide Code)
# ==================================================================================================

def handle-wait []: nothing -> nothing {
  let input = (^cat | from json)
  if ($input.wait_kind? == "permission_confirm") {
    ^workmux set-window-status waiting
  }
}

def main [] {
  try {
    handle-wait
  } catch {
    null
  }
}
