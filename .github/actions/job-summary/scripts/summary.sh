#!/usr/bin/env bash
set -euo pipefail

if [[ "$JOB_STATUS" != "success" ]]; then
  STATUS="❌ Failed"
elif [[ "${DRY_RUN:-false}" == "true" ]]; then
  STATUS="🧪 Dry Run"
else
  STATUS="✅ Success"
fi

if [[ -n "${BUILD_DURATION:-}" ]]; then
  DURATION="$((BUILD_DURATION / 60))m $((BUILD_DURATION % 60))s"
else
  DURATION="n/a"
fi

BACKPORT_STATUS="disabled"
KSU_SUMMARY="false"
if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
  BACKPORT_STATUS="auto"
  if [[ -n "${KSU_DRIVER_VER:-}" ]]; then
    KSU_SUMMARY="true (${KSU_DRIVER_VER})"
  else
    KSU_SUMMARY="true"
  fi
fi

row() {
  # shellcheck disable=SC2016  # backticks are literal Markdown
  printf '| %s | `%s` |\n' "$1" "$2"
}

{
  echo "## 🚀 ${KERNEL_NAME:-NovaKernel} — \`${VARIANT}\`"
  echo
  echo "| Field | Value |"
  echo "|:--|:--|"
  row "Status" "$STATUS"
  row "OS" "${OS:-unknown}"
  row "Defconfig" "${DEFCONFIG:-unknown}"
  row "Kernel release" "${KERNEL_RELEASE:-n/a}"
  row "Clang" "${CLANG_VERSION:-unknown}"
  row "Build duration" "$DURATION"
  row "KernelSU" "$KSU_SUMMARY"
  row "NoMount" "${NOMOUNT_ENABLED:-false}"
  row "Hook" "${HOOK_TYPE:-kprobes}"
  row "Backport" "$BACKPORT_STATUS"
  row "Package" "${ZIP_NAME:-n/a}"
  row "Package mode" "${PACKAGE_MODE:-n/a}"
  row "Modules" "${KO_COUNT:-n/a}"
  row "Size" "${ZIP_SIZE:-n/a}"
  row "SHA256" "${ZIP_SHA256:-n/a}"
  row "Release" "${RELEASE_TYPE:-unknown}"
  row "Commit" "$GITHUB_SHA"
} >> "$GITHUB_STEP_SUMMARY"
