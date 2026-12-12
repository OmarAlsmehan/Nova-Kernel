#!/usr/bin/env bash

if [[ -n "${NOVA_COMMON_LOADED:-}" ]]; then
  return 0
fi
NOVA_COMMON_LOADED=1

log_info() { echo "ℹ️  $*"; }
log_ok()   { echo "✅ $*"; }
log_warn() { echo "::warning::$*"; }
die()      { echo "::error::$*"; exit 1; }

require_vars() {
  local name
  local missing=()
  for name in "$@"; do
    [[ -n "${!name:-}" ]] || missing+=("$name")
  done
  (( ${#missing[@]} == 0 )) || die "Missing required variable(s): ${missing[*]}"
}

require_files() {
  local path
  for path in "$@"; do
    [[ -f "$path" ]] || die "Missing file: $path"
  done
}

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

nova_tmp() {
  echo "${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
}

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

apply_remote_patch() {
  local url="${1:?apply_remote_patch: url is required}"
  local patch_file
  patch_file="$(mktemp "$(nova_tmp)/remote-patch.XXXXXX")"

  fetch "$url" "$patch_file"
  log_info "Applying patch"
  patch -p1 < "$patch_file"
  rm -f "$patch_file"
}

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

build_jobs() {
  local jobs
  if [[ "${LTO_MODE:-default}" == "full" && -n "${LTO_FULL_JOBS:-}" ]]; then
    jobs="$LTO_FULL_JOBS"
  else
    jobs="$(nproc)"
  fi
  [[ "$jobs" =~ ^[1-9][0-9]*$ ]] || die "Invalid parallel job count: '$jobs'"
  echo "$jobs"
}

kmake() {
  require_vars GITHUB_WORKSPACE OUT_DIR
  make -j"$(build_jobs)" -C "$GITHUB_WORKSPACE" O="$OUT_DIR" "$@"
}

resolve_build_type() {
  if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
    BUILD_TYPE=KSU
  else
    BUILD_TYPE=GKI
  fi
  export BUILD_TYPE
}

resolve_package_paths() {
  require_vars OUT_DIR VARIANT DEVICE_IMAGE TC_DIR KERNEL_NAME BUILD_TYPE
  PACKAGE_BASE="$TC_DIR/$KERNEL_NAME/$DEVICE_IMAGE/$BUILD_TYPE"
  MODULES_DIR="${MODULES_DIR:-$PACKAGE_BASE/modules}"
  export PACKAGE_BASE MODULES_DIR
  mkdir -p "$PACKAGE_BASE"
}

print_memory_diagnostics() {
  echo "::group::Host resource diagnostics"
  free -h
  swapon --show
  df -h
  sudo dmesg | grep -iE 'out of memory|oom-kill|killed process' | tail -n 10 || echo "No OOM-killer entries found"
  echo "::endgroup::"
}

start_memory_monitor() {
  local interval="${1:-60}"
  (
    while sleep "$interval"; do
      free -m | awk -v t="$(date +%T)" \
        '/^Mem:/ {ram=$3; avail=$7} /^Swap:/ {swap=$3}
         END {printf "[mem %s] ram_used=%sM ram_available=%sM swap_used=%sM\n", t, ram, avail, swap}'
    done
  ) &
  MEMORY_MONITOR_PID=$!
}

stop_memory_monitor() {
  if [[ -n "${MEMORY_MONITOR_PID:-}" ]]; then
    kill "$MEMORY_MONITOR_PID" || true
    MEMORY_MONITOR_PID=""
  fi
}
