#!/usr/bin/env nu

# ==================================================================================================
# Antigravity Desktop Config Activation
# ==================================================================================================

use config-file.nu [open-record save-atomic]

# Merge managed permission grant lists into existing user grants without losing user additions or
# duplicating entries.
def merge-permission-grants [current: record, managed: record]: nothing -> record {
  $managed
  | columns
  | reduce --fold $current {|key, acc|
    let existing = ($acc | get -o $key | default [])
    let added = ($managed | get -o $key | default [])
    $acc | upsert $key ($existing | append $added | uniq)
  }
}

# Apply managed userSettings while preserving Antigravity Desktop's mutable user state.
def main [
  --config: path # Wrapper-supplied JSON with the config directory and managed userSettings
] {
  let config = (open $config)
  ^install -d -m 0700 $config.configDir
  let config_dir = ($config.configDir | path expand --strict)
  let target = ($config_dir | path join "config.json")

  let current = (open-record $target)
  let current_user_settings = ($current | get -o userSettings | default {})

  mut user_settings = (
    $current_user_settings
    | merge deep --strategy overwrite $config.userSettings
  )

  let managed_grants = ($config.userSettings | get -o globalPermissionGrants)
  if ($managed_grants != null) and ($managed_grants | describe | str starts-with "record") {
    let current_grants = ($current_user_settings | get -o globalPermissionGrants | default {})
    $user_settings = (
      $user_settings
      | upsert globalPermissionGrants (merge-permission-grants $current_grants $managed_grants)
    )
  }

  let updated = ($current | upsert userSettings $user_settings)
  save-atomic ($updated | to json) $target
}
