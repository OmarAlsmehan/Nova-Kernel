#!/usr/bin/env bash
# Pack-process helpers, sourced by every script in this directory.
# Generic helpers (logging, validation, build paths) live in .github/lib/common.sh.
set -euo pipefail

source "${GITHUB_WORKSPACE:?GITHUB_WORKSPACE is required}/.github/lib/common.sh"

# Sets KSU_VERSION_SUFFIX to "-<version>" for KSU builds, or "" otherwise.
resolve_ksu_version_suffix() {
  KSU_VERSION_SUFFIX=""
  [[ "$BUILD_TYPE" == "KSU" ]] || return 0

  local cmd_file="$OUT_DIR/drivers/kernelsu/.ksu.o.cmd"
  local version

  if [[ ! -f "$cmd_file" ]]; then
    log_warn "KernelSU build metadata not found ($cmd_file); the package name gets no version suffix"
    return 0
  fi

  if version="$(grep -oP -- '-DKSU_VERSION=\K[0-9]+' "$cmd_file" | sed -n 1p)" && [[ -n "$version" ]]; then
    KSU_VERSION_SUFFIX="-$version"
  else
    log_warn "KSU_VERSION not found in $cmd_file; the package name gets no version suffix"
  fi
}

# Computes ZIP_NAME / ZIP_PATH once, so every packaging script shares them.
# Needs resolve_build_type and resolve_package_paths first.
make_zip_name() {
  require_vars KERNEL_NAME OS VARIANT PACKAGE_BASE
  resolve_ksu_version_suffix
  ZIP_NAME="${KERNEL_NAME}_${OS}_$(date +%Y%m%d-%H%M)_${BUILD_TYPE}${KSU_VERSION_SUFFIX}_${VARIANT}.zip"
  ZIP_PATH="$PACKAGE_BASE/$ZIP_NAME"
  export ZIP_NAME ZIP_PATH
}
