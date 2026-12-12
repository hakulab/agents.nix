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

# Sync managed Antigravity settings into config.json while preserving mutable user state and grants.
def sync-config [config_dir_raw: path, managed: record] {
  ^install -d -m 0700 $config_dir_raw
  let config_dir = ($config_dir_raw | path expand --strict)
  let target = ($config_dir | path join "config.json")

  let current = (open-record $target)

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
}

# Sync managed UI preferences into app_storage.json while preserving unmanaged runtime keys.
def sync-app-storage [app_storage_dir_raw: any, managed: any] {
  if (
    ($app_storage_dir_raw == null)
    or ($managed == null)
    or not ($managed | describe | str starts-with "record")
    or ($managed | is-empty)
  ) {
    return
  }

  ^install -d -m 0700 $app_storage_dir_raw
  let app_storage_dir = ($app_storage_dir_raw | path expand --strict)
  let target = ($app_storage_dir | path join "app_storage.json")

  let current = (open-record $target)
  let updated = ($current | merge $managed)
  save-atomic ($updated | to json) $target
}

# Apply managed Antigravity Desktop configuration while preserving mutable user state.
def main [
  --config: path # Wrapper-supplied JSON with config paths and managed payloads
] {
  let payload = (open $config)
  sync-config $payload.configDir ($payload | get -o config | default {})
  sync-app-storage ($payload | get -o appStorageDir) ($payload | get -o appStorage)
}
