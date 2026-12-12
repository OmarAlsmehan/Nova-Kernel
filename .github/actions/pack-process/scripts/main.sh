#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

resolve_build_type
resolve_package_paths
make_zip_name

log_info "Packing $ZIP_NAME ($DEVICE_IMAGE, $BUILD_TYPE)"

shopt -s nullglob
MODULE_FILES=("$MODULES_DIR"/*.ko)
shopt -u nullglob
KO_COUNT="${#MODULE_FILES[@]}"

if (( KO_COUNT > 0 )); then
  PACKAGE_MODE=GKI
  PACKER="$SCRIPT_DIR/gki.sh"
  log_info "📦 Detected $KO_COUNT kernel module(s) → $PACKAGE_MODE"
else
  PACKAGE_MODE=AnyKernel3
  PACKER="$SCRIPT_DIR/anykernel3.sh"
  log_info "📦 No kernel modules detected → $PACKAGE_MODE"
fi
export KO_COUNT PACKAGE_MODE

bash "$PACKER"

[[ -f "$ZIP_PATH" ]] || die "Package was not created: $ZIP_PATH"

ZIP_SHA256="$(sha256sum "$ZIP_PATH" | awk '{print $1}')"
ZIP_SIZE="$(du -sh "$ZIP_PATH" | cut -f1)"
persist_env KO_COUNT PACKAGE_MODE ZIP_PATH ZIP_NAME ZIP_SHA256 ZIP_SIZE

log_ok "Package ready: $ZIP_NAME ($PACKAGE_MODE, $ZIP_SIZE)"
echo "SHA256: $ZIP_SHA256"
