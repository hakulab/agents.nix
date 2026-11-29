#!/usr/bin/env bash

# ==================================================================================================
# Auth Profile Loader
# ==================================================================================================

set -euo pipefail

unset @profileEnvVars@

__active_profile="@profilePath@"
if [[ -f "$__active_profile" ]]; then
  # shellcheck disable=SC1090  # dynamic profile path resolved at runtime
  . "$__active_profile"
else
  echo "@label@: no active auth profile at ${__active_profile}" >&2
  exit 1
fi
