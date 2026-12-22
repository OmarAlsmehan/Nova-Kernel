#!/usr/bin/env bash
# Load centralized config and export it to $GITHUB_ENV for all subsequent steps.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/config/nova-env.sh"

mark_stage "Load centralized config"
resolve_device_config "$VARIANT"

TOOLS_HASH="$(printf '%s\n%s\n%s' "$AVBTOOL_URL" "$AK3_REPO" "$AK3_BANNER_URL" | sha256sum | cut -c1-12)"
STOCK_HASH="$(printf '%s' "$STOCK_IMAGE_URL" | sha256sum | cut -c1-12)"

EXPORTS=(
  KERNEL_NAME
  OS
  DEFCONFIG
  CLANG_VERSION
  CLANG_URL
  AVBTOOL_URL
  KSU_SETUP_URL
  NOMOUNT_SETUP_URL
  BACKPORT_PATCH_URL
  HOOK_PATCH_URL_SCOPE_MIN
  HOOK_PATCH_URL_RKSU
  HOOK_PATCH_URL_SYSCALL
  HOOK_PATCH_URL_INLINE
  AK3_REPO
  AK3_BANNER_URL
  DTB_NAME
  DEVICE_IMAGE
  STOCK_IMAGE_URL
  BOOTLOADER_PATTERN
  TG_THREAD_ID
  TG_CHAT_ID_OWNER
  TG_CHAT_ID_SELFTEST
  TG_CHAT_ID_BETA
  TG_CHAT_ID_STABLE
  TOOLS_HASH
  STOCK_HASH
)

for name in "${EXPORTS[@]}"; do
  printf '%s=%s\n' "$name" "${!name}" >> "$GITHUB_ENV"
done

log_header "Config loaded"
log_kv "Variant" "$VARIANT ($DEVICE_IMAGE)"
log_kv "Detected OS" "$OS"
log_kv "Defconfig" "$DEFCONFIG"
log_kv "Toolchain" "$CLANG_VERSION"
