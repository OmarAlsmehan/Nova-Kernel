#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"
trap log_endgroup EXIT

log_header "AnyKernel3 packaging"

AK3_DIR="$RUNNER_TEMP/${KERNEL_NAME:?KERNEL_NAME is required}-AnyKernel3"
rm -rf "$AK3_DIR"

if [[ -n "${TOOLS_DIR:-}" && -d "$TOOLS_DIR/AnyKernel3" ]]; then
  cp -a "$TOOLS_DIR/AnyKernel3" "$AK3_DIR"
else
  git clone --depth=1 "${AK3_REPO:?AK3_REPO is required}" "$AK3_DIR"
fi

: "${DTB_NAME:?DTB_NAME is required — check .github/config/nova-env.sh}"

cp "$OUT_DIR/arch/arm64/boot/Image" "$AK3_DIR/Image"
cp "$OUT_DIR/arch/arm64/boot/dts/vendor/qcom/$DTB_NAME" "$AK3_DIR/dtb"
cp "$OUT_DIR/arch/arm64/boot/dtbo.img" "$AK3_DIR/dtbo.img"

: "${ZIP_NAME:?ZIP_NAME must be set by main.sh before calling this script}"
ZIP_PATH="$PACKAGE_BASE/$ZIP_NAME"

log_group "Zipping ${ZIP_NAME}"
(
  cd "$AK3_DIR"
  zip -r -9 "$ZIP_PATH" . -x '.git' -x '.git/*' -x '*/.git/*'
)
log_endgroup

log_ok "AnyKernel3 package created"
