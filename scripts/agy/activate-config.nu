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

# Apply managed Antigravity Desktop configuration while preserving mutable user state.
def main [
  --config: path # Wrapper-supplied JSON with config paths and managed payloads
] {
  let payload = (open $config)
  ^install -d -m 0700 $payload.configDir
  let config_dir = ($payload.configDir | path expand --strict)
  let target = ($config_dir | path join "config.json")

  let current = (open-record $target)
  let managed = ($payload | get -o config | default {})

  mut updated = (
    $current
    | merge deep --strategy overwrite $managed
  )

  let managed_grants = ($managed | get -o userSettings.globalPermissionGrants)
  if ($managed_grants != null) and ($managed_grants | describe | str starts-with "record") {
    let current_grants = ($current | get -o userSettings.globalPermissionGrants | default {})
    let merged_grants = (merge-permission-grants $current_grants $managed_grants)
    $updated = ($updated | upsert userSettings.globalPermissionGrants $merged_grants)
  }

  save-atomic ($updated | to json) $target

  let app_storage_dir_raw = ($payload | get -o appStorageDir)
  let managed_app_storage = ($payload | get -o appStorage)
  if (
    ($app_storage_dir_raw != null)
    and ($managed_app_storage != null)
    and ($managed_app_storage | describe | str starts-with "record")
    and ($managed_app_storage | is-not-empty)
  ) {
    ^install -d -m 0700 $app_storage_dir_raw
    let app_storage_dir = ($app_storage_dir_raw | path expand --strict)
    let app_storage_target = ($app_storage_dir | path join "app_storage.json")

    let current_app_storage = (open-record $app_storage_target)
    let updated_app_storage = ($current_app_storage | merge $managed_app_storage)
    save-atomic ($updated_app_storage | to json) $app_storage_target
  }
}
