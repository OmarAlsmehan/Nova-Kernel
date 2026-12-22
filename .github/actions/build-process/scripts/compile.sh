#!/usr/bin/env bash
# Compile the kernel with live unmuted output and save build.log for failure reporting.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
cd "$GITHUB_WORKSPACE"

mark_stage "Kernel compilation"

log_header "Kernel compilation"
log_kv "Device" "${VARIANT} (${DEVICE_IMAGE})"
log_kv "OS" "${OS}"
log_kv "Jobs" "$(nproc)"
log_kv "Clang" "$(clang --version | head -n1)"

export CCACHE_COMPILERCHECK="string:${CLANG_VERSION}"
export CCACHE_SLOPPINESS="time_macros,file_macro"

# Always record elapsed build duration even if compilation fails.
SECONDS=0
trap 'echo "BUILD_DURATION=$SECONDS" >> "$GITHUB_ENV"' EXIT

make -j"$(nproc)" -C "$GITHUB_WORKSPACE" O="$OUT_DIR" CC="ccache clang" 2>&1 | tee "$RUNNER_TEMP/build.log"

KERNEL_RELEASE="$(cat "$OUT_DIR/include/config/kernel.release")"
echo "KERNEL_RELEASE=$KERNEL_RELEASE" >> "$GITHUB_ENV"

# Extract KernelSU driver version once for packaging, Telegram, and job summary.
KSU_DRIVER_VER=""
if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
  KSU_CMD_FILE="$OUT_DIR/drivers/kernelsu/.ksu.o.cmd"
  if [[ ! -f "$KSU_CMD_FILE" && -d "$OUT_DIR/drivers/kernelsu" ]]; then
    mapfile -t CMD_FILES < <(find "$OUT_DIR/drivers/kernelsu" -maxdepth 2 -name '.*.o.cmd')
    KSU_CMD_FILE="${CMD_FILES[0]:-}"
  fi
  if [[ -f "$KSU_CMD_FILE" ]] && [[ "$(<"$KSU_CMD_FILE")" =~ -DKSU_VERSION=([0-9]+) ]]; then
    KSU_DRIVER_VER="${BASH_REMATCH[1]}"
  fi
fi
echo "KSU_DRIVER_VER=$KSU_DRIVER_VER" >> "$GITHUB_ENV"

log_header "ccache stats"
if ! ccache -s; then
  log_warn "ccache stats unavailable"
fi
log_ok "Kernel compilation finished (${KERNEL_RELEASE})"
