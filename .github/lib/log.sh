#!/usr/bin/env bash
# Shared log helpers. Source this file, do not execute it.

LOG_RULE="━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

log_header() {
  echo
  echo "$LOG_RULE"
  echo "  $1"
  echo "$LOG_RULE"
}

log_kv()       { printf '  %-12s %s\n' "$1:" "$2"; }
log_info()     { echo "ℹ️  $*"; }
log_ok()       { echo "✅ $*"; }
log_warn()     { echo "::warning::$*"; }
log_error()    { echo "::error::$*"; }
log_group()    { echo "::group::$*"; }
log_endgroup() { echo "::endgroup::"; }
