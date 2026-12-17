#!/usr/bin/env nu

# ==================================================================================================
# Project Notify Stub
# ==================================================================================================

def --wrapped main [...args: string] {
  let stdin = try { ^cat } catch { "" }
  {
    args: $args
    stdin: $stdin
  }
  | to json --raw
  | append ""
  | str join "\n"
  | save --append $env.NOTIFY_LOG
}
