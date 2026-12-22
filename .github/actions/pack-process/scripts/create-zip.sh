#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

ZIP_DIR="$PACKAGE_BASE/.zip-staging"
IMG_DIR="$ZIP_DIR/images"
META_DIR="$ZIP_DIR/META-INF/com/google/android"
rm -rf "$ZIP_DIR"
mkdir -p "$IMG_DIR" "$META_DIR"

if [[ -n "${TOOLS_DIR:-}" && -f "$TOOLS_DIR/banner" ]]; then
    cp "$TOOLS_DIR/banner" "$ZIP_DIR/banner"
else
    curl --fail-with-body -L --show-error --no-progress-meter "${AK3_BANNER_URL:?AK3_BANNER_URL is required}" -o "$ZIP_DIR/banner"
fi

cp "$PACKAGE_BASE/boot.img" "$IMG_DIR/boot.img"
cp "$PACKAGE_BASE/dtbo.img" "$IMG_DIR/dtbo.img"
cp "$PACKAGE_BASE/vendor_boot.img" "$IMG_DIR/vendor_boot.img"

cat > "$META_DIR/updater-script" <<'UPDATER_EOF'
# Dummy file; update-binary is a shell script.
UPDATER_EOF

cat > "$META_DIR/update-binary" <<'FLASH_EOF'
#!/sbin/sh

OUTFD=/proc/self/fd/$2
ZIPFILE="$3"
TMPDIR="/tmp/nova"

package_extract_dir() {
    local entry outfile
    for entry in $(unzip -l "$ZIPFILE" | tail -n+4 | grep -v '/$' | grep -o " $1.*$" | cut -c2-); do
        outfile="$(echo "$entry" | sed "s|${1}|${2}|")"
        mkdir -p "$(dirname "$outfile")" || abort "Cannot create directory for $outfile"
        unzip -p "$ZIPFILE" "$entry" > "$outfile" || abort "Extraction failed: $entry"
    done
}

ui_print() {
    while [ "$1" ]; do
        echo "ui_print $1" >> "$OUTFD"
        echo "ui_print" >> "$OUTFD"
        shift
    done
}

abort() {
    ui_print " "
    ui_print "✖ $1"
    exit 1
}

ui_printfile() {
    unzip -p "$ZIPFILE" "$1" | while IFS= read -r line; do
        ui_print "$line"
    done
}

write_raw_image() {
    dd if="$1" of="$2" bs=4M || abort "Flashing $2 failed. DO NOT REBOOT: flash again or restore stock."
}

set_progress() {
    echo "set_progress $1" >> "$OUTFD"
}

set_progress 0
ui_printfile "banner"
ui_print " "
ui_print " "

BOOTLOADER="$(getprop ro.boot.bootloader)"
echo "$BOOTLOADER" | grep -qE "__BOOTLOADER_PATTERN__" || abort "Unsupported device ($BOOTLOADER). This zip is for __DEVICE__ only."

rm -rf "$TMPDIR"
mkdir -p "$TMPDIR" || abort "Cannot create $TMPDIR"

ui_print "→ Extracting images..."
package_extract_dir "images" "$TMPDIR/"
set_progress 0.2

# Check everything before writing the first partition.
for img in boot dtbo vendor_boot; do
    [ -s "$TMPDIR/$img.img" ] || abort "Missing after extraction: $img.img"
    [ -b "/dev/block/bootdevice/by-name/$img" ] || abort "Partition not found: $img"
done

ui_print "→ Flashing boot.img..."
write_raw_image "$TMPDIR/boot.img" "/dev/block/bootdevice/by-name/boot"
set_progress 0.4

ui_print "→ Flashing dtbo.img..."
write_raw_image "$TMPDIR/dtbo.img" "/dev/block/bootdevice/by-name/dtbo"
set_progress 0.6

ui_print "→ Flashing vendor_boot.img..."
write_raw_image "$TMPDIR/vendor_boot.img" "/dev/block/bootdevice/by-name/vendor_boot"
set_progress 0.8

rm -rf "$TMPDIR"
set_progress 1.0

ui_print " "
ui_print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
ui_print "  Done! __KERNEL_NAME__ installed successfully."
ui_print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
ui_print " "
FLASH_EOF
sed -i "s|__KERNEL_NAME__|${KERNEL_NAME:?KERNEL_NAME is required}|g" "$META_DIR/update-binary"
sed -i "s|__BOOTLOADER_PATTERN__|${BOOTLOADER_PATTERN:?BOOTLOADER_PATTERN is required}|g" "$META_DIR/update-binary"
sed -i "s|__DEVICE__|${VARIANT:?VARIANT is required}|g" "$META_DIR/update-binary"
chmod +x "$META_DIR/update-binary"

: "${ZIP_NAME:?ZIP_NAME must be set by main.sh before calling this script}"
ZIP_PATH="$PACKAGE_BASE/$ZIP_NAME"
log_group "Zipping ${ZIP_NAME}"
(
    cd "$ZIP_DIR"
    zip -r -9 "$ZIP_PATH" images META-INF banner
)
log_endgroup
rm -rf "$ZIP_DIR"

log_ok "GKI package created"
