#!/usr/bin/env bash
# Shared logging and stage-tracking helpers. Source this file; do not execute it.

LOG_RULE="━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
_LOG_GROUP_OPEN=0

log_header() {
  echo
  echo "$LOG_RULE"
  echo "  $1"
  echo "$LOG_RULE"
}

log_kv()       { printf '  %-14s %s\n' "$1:" "$2"; }
log_info()     { echo "ℹ️  $*"; }
log_ok()       { echo "✅ $*"; }
log_warn()     { echo "::warning::$*"; }
log_error()    { echo "::error::$*"; }

log_group() {
  _LOG_GROUP_OPEN=1
  echo "::group::$*"
}

log_endgroup() {
  if [[ "$_LOG_GROUP_OPEN" == "1" ]]; then
    _LOG_GROUP_OPEN=0
    echo "::endgroup::"
  fi
}

# Record the active pipeline stage so failure notifications show exactly where a build stopped.
mark_stage() {
  if [[ -n "${RUNNER_TEMP:-}" ]]; then
    printf '%s\n' "$1" > "$RUNNER_TEMP/current_stage.txt"
  fi
}
