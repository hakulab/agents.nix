#!/usr/bin/env nu

# ==================================================================================================
# Antigravity Desktop Config Activation Tests
# ==================================================================================================

use std/assert
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "activate-config.nu")

def "test activation creates config.json when missing" [] {
  let dir = (mktemp --directory | path expand --strict)
  let config_dir = ($dir | path join "config")
  let config_file = ($dir | path join "activation.json")
  let managed = {
    enableTerminalSandbox: true
    globalPermissionGrants: {
      allow: [
        "command(git status)"
        "read_file(/docs)"
      ]
      ask: []
      deny: ["read_file(/secrets/key)"]
    }
  }
  {
    configDir: $config_dir
    userSettings: $managed
  }
  | to json
  | save $config_file

  let run = run-script $SCRIPT --config $config_file
  assert equal $run.exit_code 0 $run.stderr
  assert equal (open ($config_dir | path join "config.json")) {
    userSettings: $managed
  }
}

def "test activation preserves plugins, UI preferences, and user permission grants idempotently" [] {
  let dir = (mktemp --directory | path expand --strict)
  let target = ($dir | path join "config.json")
  let config_file = ($dir | path join "activation.json")
  {
    plugins: {
      swarm: {enabled: true}
    }
    userSettings: {
      theme: "dark"
      enableTerminalSandbox: false
      globalPermissionGrants: {
        allow: [
          "command(user-tool)"
          "command(git status)"
        ]
        ask: ["command(rm)"]
        deny: ["read_file(/user/secret)"]
      }
    }
  }
  | to json
  | save $target
  {
    configDir: $dir
    userSettings: {
      enableTerminalSandbox: true
      customFlag: "on"
      globalPermissionGrants: {
        allow: [
          "command(git status)"
          "command(rg)"
        ]
        ask: []
        deny: ["read_file(/managed/secret)"]
      }
    }
  }
  | to json
  | save $config_file

  let first = run-script $SCRIPT --config $config_file
  assert equal $first.exit_code 0 $first.stderr

  let second = run-script $SCRIPT --config $config_file
  assert equal $second.exit_code 0 $second.stderr

  assert equal (open $target) {
    plugins: {
      swarm: {enabled: true}
    }
    userSettings: {
      theme: "dark"
      enableTerminalSandbox: true
      customFlag: "on"
      globalPermissionGrants: {
        allow: [
          "command(user-tool)"
          "command(git status)"
          "command(rg)"
        ]
        ask: ["command(rm)"]
        deny: [
          "read_file(/user/secret)"
          "read_file(/managed/secret)"
        ]
      }
    }
  }
}
