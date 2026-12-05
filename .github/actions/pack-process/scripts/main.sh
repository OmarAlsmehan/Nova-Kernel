#!/usr/bin/env bash
# Entry point of the pack-process action: picks GKI or AnyKernel3 packaging
# depending on whether kernel modules were built, then publishes the result
# (zip path, size, checksum) to the following workflow steps.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

resolve_build_type
resolve_package_paths
make_zip_name

banner "${KERNEL_NAME} — Pack Process"
print_kv "Device" "$DEVICE_IMAGE ($VARIANT)"
print_kv "Type" "$BUILD_TYPE"
print_kv "Package" "$ZIP_NAME"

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

echo
banner "  ✅ Package ready"
print_kv "Name" "$ZIP_NAME"
print_kv "Mode" "$PACKAGE_MODE"
print_kv "Size" "$ZIP_SIZE"
print_kv "SHA256" "$ZIP_SHA256"
