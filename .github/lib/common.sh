#!/usr/bin/env bash
# ============================================================
# NovaKernel CI — shared helpers
# Source this file; do not execute it:
#   source "$GITHUB_WORKSPACE/.github/lib/common.sh"
#
# Nothing in here silences output: every command prints what it
# does, and every failure is reported with a clear message.
# ============================================================

if [[ -n "${NOVA_COMMON_LOADED:-}" ]]; then
  return 0
fi
NOVA_COMMON_LOADED=1

NOVA_RULE='━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

# ── Logging ───────────────────────────────────────────────────
log_info() { echo "ℹ️  $*"; }
log_ok()   { echo "✅ $*"; }
log_warn() { echo "::warning::$*"; }
die()      { echo "::error::$*"; exit 1; }

banner() {
  echo "$NOVA_RULE"
  echo "$*"
  echo "$NOVA_RULE"
}

print_kv() {
  printf '  %-12s %s\n' "$1:" "$2"
}

# ── Validation ────────────────────────────────────────────────
# require_vars NAME...   — every named variable must be set and non-empty.
require_vars() {
  local name
  local missing=()
  for name in "$@"; do
    [[ -n "${!name:-}" ]] || missing+=("$name")
  done
  (( ${#missing[@]} == 0 )) || die "Missing required variable(s): ${missing[*]}"
}

# require_files PATH...  — every path must be an existing regular file.
require_files() {
  local path
  for path in "$@"; do
    [[ -f "$path" ]] || die "Missing file: $path"
  done
}

# ── Environment hand-off between steps ────────────────────────
# persist_env NAME...    — append the current value of each shell variable
# to $GITHUB_ENV so later steps see it. Multi-line values are supported.
persist_env() {
  local name value
  : "${GITHUB_ENV:?GITHUB_ENV is not set — run inside GitHub Actions}"
  for name in "$@"; do
    [[ -v "$name" ]] || die "persist_env: variable is not set: $name"
    value="${!name}"
    if [[ "$value" == *$'\n'* ]]; then
      printf '%s<<__NOVA_EOF__\n%s\n__NOVA_EOF__\n' "$name" "$value"
    else
      printf '%s=%s\n' "$name" "$value"
    fi
  done >> "$GITHUB_ENV"
}

# ── Downloads ─────────────────────────────────────────────────
nova_tmp() {
  echo "${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
}

# fetch URL DEST [MAX_SECONDS]
# Resumes nothing, retries transient failures, fails on HTTP errors and
# prints a one-line transfer summary instead of a progress meter.
fetch() {
  local url="${1:?fetch: url is required}"
  local dest="${2:?fetch: destination is required}"
  local max_time="${3:-300}"

  log_info "Downloading: $url"
  curl -fL --retry 5 --retry-delay 3 --connect-timeout 20 --max-time "$max_time" \
    --no-progress-meter \
    -w '   -> HTTP %{http_code}, %{size_download} bytes in %{time_total}s\n' \
    -o "$dest" "$url"
}

# run_remote_script URL [ARGS...]
# Downloads the script completely first, then runs it from the current
# directory. A failed download never executes a partial script.
run_remote_script() {
  local url="${1:?run_remote_script: url is required}"
  shift
  local script
  script="$(mktemp "$(nova_tmp)/remote-script.XXXXXX")"

  fetch "$url" "$script"
  log_info "Running remote script${*:+ with args: $*}"
  bash "$script" "$@"
  rm -f "$script"
}

# apply_remote_patch URL   — download a patch and apply it with `patch -p1`.
apply_remote_patch() {
  local url="${1:?apply_remote_patch: url is required}"
  local patch_file
  patch_file="$(mktemp "$(nova_tmp)/remote-patch.XXXXXX")"

  fetch "$url" "$patch_file"
  log_info "Applying patch"
  patch -p1 < "$patch_file"
  rm -f "$patch_file"
}

# extract_archive ARCHIVE DEST_DIR
# Zip archives use unzip; everything else goes through tar, which detects
# gzip / xz / bzip2 / zstd by itself and fails loudly on unknown input.
extract_archive() {
  local archive="${1:?extract_archive: archive is required}"
  local dest="${2:?extract_archive: destination is required}"
  local type
  type="$(file -b "$archive")"

  log_info "Archive type: $type"
  mkdir -p "$dest"
  case "$type" in
    *"Zip archive data"*) unzip -o "$archive" -d "$dest" ;;
    *)                    tar -xf "$archive" -C "$dest" ;;
  esac
}

# ── Kernel build paths ────────────────────────────────────────
# Runs the kernel make with the standard source / output directories.
kmake() {
  require_vars GITHUB_WORKSPACE OUT_DIR
  make -j"$(nproc)" -C "$GITHUB_WORKSPACE" O="$OUT_DIR" "$@"
}

resolve_build_type() {
  if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
    BUILD_TYPE=KSU
  else
    BUILD_TYPE=GKI
  fi
  export BUILD_TYPE
}

# Needs resolve_build_type first. Exports PACKAGE_BASE and MODULES_DIR.
resolve_package_paths() {
  require_vars OUT_DIR VARIANT DEVICE_IMAGE TC_DIR KERNEL_NAME BUILD_TYPE
  PACKAGE_BASE="$TC_DIR/$KERNEL_NAME/$DEVICE_IMAGE/$BUILD_TYPE"
  MODULES_DIR="${MODULES_DIR:-$PACKAGE_BASE/modules}"
  export PACKAGE_BASE MODULES_DIR
  mkdir -p "$PACKAGE_BASE"
}

# ── Diagnostics ───────────────────────────────────────────────
# Prints memory, swap, disk and OOM-killer state. Call it when a heavy step
# (the kernel build) fails, so an out-of-memory kill is visible in the log.
print_memory_diagnostics() {
  local kernel_log
  echo "::group::Host resource diagnostics"
  free -h
  swapon --show
  df -h
  echo "--- kernel log (OOM killer):"
  if kernel_log="$(sudo dmesg 2>&1)"; then
    grep -iE 'out of memory|oom-kill|killed process' <<< "$kernel_log" | tail -n 10 \
      || echo "No OOM-killer entries in the kernel log"
  else
    echo "Kernel log is not readable: $kernel_log"
  fi
  echo "::endgroup::"
}
