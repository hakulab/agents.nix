#!/usr/bin/env nu

# ==================================================================================================
# Antigravity CLI Auto-Format Hook Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "auto-format.nu")

def "test agy auto-format forwards Path and skips failed tool calls" [] {
  let cwd = (mktemp --directory | path expand)
  let dir = (mktemp --directory)
  let log = ($dir | path join "calls.txt")
  let config_file = ($dir | path join "config.json")

  {fileFormatter: ($env.NU_TEST_STUBS | path join "file-formatter")} | to json | save $config_file

  let ok_run = with-env {STUB_LOG: $log} {
    {
      cwd: $cwd
      toolCall: {name: "write_file", args: {Path: "notes.md"}}
    }
    | to json
    | run-script $SCRIPT --config $config_file
  }
  assert equal $ok_run.exit_code 0 $ok_run.stderr
  assert equal ($ok_run.stdout | from json) {}
  assert equal (open $log | str trim) ($cwd | path join "notes.md")

  rm $log
  let err_run = with-env {STUB_LOG: $log} {
    {
      cwd: $cwd
      error: "permission denied"
      toolCall: {name: "write_file", args: {Path: "notes.md"}}
    }
    | to json
    | run-script $SCRIPT --config $config_file
  }
  assert equal $err_run.exit_code 0 $err_run.stderr
  assert equal ($err_run.stdout | from json) {}
  assert (not ($log | path exists))
}
