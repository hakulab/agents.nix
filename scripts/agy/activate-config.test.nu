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
    plugins: {
      swarm: {enabled: true}
    }
    userSettings: {
      permissionPreset: "AGENT_PERMISSION_PRESET_TURBO"
      enableTerminalSandbox: false
      nonWorkspaceFileAccessPolicy: "AGENT_SETTING_POLICY_ALLOW"
      globalPermissionGrants: {
        allow: [
          "command(git status)"
          "read_file(/docs)"
        ]
        ask: []
        deny: ["read_file(/secrets/key)"]
      }
    }
  }

  {
    configDir: $config_dir
    config: $managed
  }
  | to json
  | save $config_file

  let run = run-script $SCRIPT --config $config_file
  assert equal $run.exit_code 0 $run.stderr
  assert equal (open ($config_dir | path join "config.json")) $managed
}

def "test activation merges plugins and preserves preferences and user grants idempotently" [] {
  let dir = (mktemp --directory | path expand --strict)
  let target = ($dir | path join "config.json")
  let config_file = ($dir | path join "activation.json")
  {
    plugins: {
      existing: {enabled: true}
    }
    userSettings: {
      fontSize: 14
      enableTerminalSandbox: true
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
    config: {
      plugins: {
        swarm: {enabled: true}
      }
      userSettings: {
        enableTerminalSandbox: false
        themeMode: "THEME_MODE_INHERIT"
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
  }
  | to json
  | save $config_file

  let first = run-script $SCRIPT --config $config_file
  assert equal $first.exit_code 0 $first.stderr

  let second = run-script $SCRIPT --config $config_file
  assert equal $second.exit_code 0 $second.stderr

  assert equal (open $target) {
    plugins: {
      existing: {enabled: true}
      swarm: {enabled: true}
    }
    userSettings: {
      fontSize: 14
      enableTerminalSandbox: false
      themeMode: "THEME_MODE_INHERIT"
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

def "test activation creates and merges app storage while preserving unmanaged keys" [] {
  let dir = (mktemp --directory | path expand --strict)
  let config_dir = ($dir | path join "config")
  let app_storage_dir = ($dir | path join "app-storage")
  let app_storage_target = ($app_storage_dir | path join "app_storage.json")
  let config_file = ($dir | path join "activation.json")

  let managed_config = {
    userSettings: {
      conversationWidth: "CONVERSATION_WIDTH_WIDE"
      artifactWidth: "ARTIFACT_WIDTH_WIDE"
      nativeMemoryEnabled: true
    }
  }

  let managed_app_storage = {
    projectsGroupBy: "project"
    sidebar_auto_pin: "true"
    sendMessageShortcut: "modEnter"
  }

  {
    configDir: $config_dir
    appStorageDir: $app_storage_dir
    appStorage: $managed_app_storage
    config: $managed_config
  }
  | to json
  | save $config_file

  let first = run-script $SCRIPT --config $config_file
  assert equal $first.exit_code 0 $first.stderr
  assert equal (open ($config_dir | path join "config.json")) $managed_config
  assert equal (open $app_storage_target) $managed_app_storage

  {
    projectsGroupBy: "recency"
    projectsOrder: '["a","b"]'
    enable-agy-hub-cua-beta: "true"
  }
  | to json
  | save --force $app_storage_target

  let second = run-script $SCRIPT --config $config_file
  assert equal $second.exit_code 0 $second.stderr

  assert equal (open $app_storage_target) {
    projectsGroupBy: "project"
    projectsOrder: '["a","b"]'
    enable-agy-hub-cua-beta: "true"
    sidebar_auto_pin: "true"
    sendMessageShortcut: "modEnter"
  }
}

def "test activation skips app storage when payload is empty" [] {
  let dir = (mktemp --directory | path expand --strict)
  let config_dir = ($dir | path join "config")
  let app_storage_dir = ($dir | path join "app-storage")
  let config_file = ($dir | path join "activation.json")

  let managed_config = {
    userSettings: {
      themeMode: "THEME_MODE_INHERIT"
    }
  }

  {
    configDir: $config_dir
    appStorageDir: $app_storage_dir
    appStorage: {}
    config: $managed_config
  }
  | to json
  | save $config_file

  let run = run-script $SCRIPT --config $config_file
  assert equal $run.exit_code 0 $run.stderr
  assert equal (open ($config_dir | path join "config.json")) $managed_config
  assert (not (($app_storage_dir | path join "app_storage.json") | path exists))
}
