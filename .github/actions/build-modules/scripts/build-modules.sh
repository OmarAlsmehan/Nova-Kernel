#!/usr/bin/env bash
# Install built kernel modules and stage them for packaging.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
cd "$GITHUB_WORKSPACE"

mark_stage "Build modules"

[[ -f "$OUT_DIR/include/config/kernel.release" ]] || {
  log_error "kernel.release not found; kernel build did not finish"
  exit 1
}

TYPE=GKI
[[ "${KERNELSU_ENABLED:-false}" == "true" ]] && TYPE=KSU
OUTPUT_DIR="$TC_DIR/${KERNEL_NAME:?KERNEL_NAME is required}/$DEVICE_IMAGE/$TYPE"
MODOUT="$OUTPUT_DIR/modules"
rm -rf "$MODOUT"
mkdir -p "$MODOUT"

log_header "Installing kernel modules"
make -j"$(nproc)" -C "$GITHUB_WORKSPACE" O="$OUT_DIR" \
  INSTALL_MOD_PATH="$OUT_DIR/modules" INSTALL_MOD_STRIP=1 modules_install

KREL="$(cat "$OUT_DIR/include/config/kernel.release")"
MODLIB="$OUT_DIR/modules/lib/modules/$KREL"

find "$OUT_DIR/modules" -type f -name '*.ko' -exec cp -f '{}' "$MODOUT/" \;

for file in modules.alias modules.dep modules.softdep modules.order; do
  [[ -f "$MODLIB/$file" ]] || continue
  if [[ "$file" == "modules.order" ]]; then
    cp -f "$MODLIB/$file" "$MODOUT/modules.load"
  else
    cp -f "$MODLIB/$file" "$MODOUT/$file"
  fi
done

if [[ -f "$MODOUT/modules.dep" ]]; then
  sed -i 's|\(kernel/[^: ]*/\)\([^: ]*\.ko\)|/lib/modules/\2|g' "$MODOUT/modules.dep"
else
  log_info "modules.dep not found — skipping path rewrite"
fi

if [[ -f "$MODOUT/modules.load" ]]; then
  sed -i 's|.*/||g' "$MODOUT/modules.load"
else
  log_info "modules.load not found — skipping path rewrite"
fi

KO_COUNT="$(find "$MODOUT" -type f -name '*.ko' | wc -l)"
echo "MODULES_DIR=$MODOUT" >> "$GITHUB_ENV"
echo "OUTPUT_DIR=$OUTPUT_DIR" >> "$GITHUB_ENV"
log_ok "Modules staged: ${KO_COUNT} .ko files"
