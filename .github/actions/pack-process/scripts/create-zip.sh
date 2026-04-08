#!/usr/bin/env bash
# Builds the flashable recovery zip (boot, dtbo, vendor_boot) at $ZIP_PATH.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

require_vars PACKAGE_BASE ZIP_PATH KERNEL_NAME AK3_BANNER_URL DEVICE_BOOTLOADER

ZIP_DIR="$PACKAGE_BASE/.zip-staging"
IMG_DIR="$ZIP_DIR/images"
META_DIR="$ZIP_DIR/META-INF/com/google/android"

rm -rf "$ZIP_DIR"
mkdir -p "$IMG_DIR" "$META_DIR"

fetch "$AK3_BANNER_URL" "$ZIP_DIR/banner" 120
for image in boot dtbo vendor_boot; do
  require_files "$PACKAGE_BASE/$image.img"
  cp "$PACKAGE_BASE/$image.img" "$IMG_DIR/$image.img"
done

cat > "$META_DIR/updater-script" <<'UPDATER_EOF'
# Dummy file; update-binary is a shell script.
UPDATER_EOF

cat > "$META_DIR/update-binary" <<'FLASH_EOF'
#!/sbin/sh

OUTFD=/proc/self/fd/$2
ZIPFILE="$3"
TMPDIR="/cache/nova"

package_extract_dir() {
    local entry outfile
    for entry in $(unzip -l "$ZIPFILE" | tail -n+4 | grep -v '/$' | grep -o " $1.*$" | cut -c2-); do
        outfile="$(echo "$entry" | sed "s|${1}|${2}|")"
        mkdir -p "$(dirname "$outfile")"
        unzip -o "$ZIPFILE" "$entry" -p > "$outfile"
    done
}

ui_print() {
    while [ "$1" ]; do
        echo "ui_print $1" >> "$OUTFD"
        echo "ui_print" >> "$OUTFD"
        shift
    done
}

ui_printfile() {
    unzip -p "$ZIPFILE" "$1" | while IFS= read -r line; do
        ui_print "$line"
    done
}

set_progress() {
    echo "set_progress $1" >> "$OUTFD"
}

abort() {
    ui_print "✖ $1"
    exit 1
}

# flash_image <image-name> <partition-name> <progress>
flash_image() {
    ui_print "→ Flashing $1.img..."
    dd if="$TMPDIR/$1.img" of="/dev/block/bootdevice/by-name/$2" || abort "Failed to flash $1.img — aborting."
    set_progress "$3"
}

set_progress 0
ui_printfile "banner"
ui_print " "
ui_print " "

BOOTLOADER="$(getprop ro.boot.bootloader)"
if ! echo "$BOOTLOADER" | grep -q "__BOOTLOADER_PREFIX__"; then
    abort "Wrong device: bootloader '$BOOTLOADER' does not match __BOOTLOADER_PREFIX__ — aborting."
fi

mount -o rw,remount -t auto /cache
mkdir -p "$TMPDIR"

ui_print "→ Extracting images..."
package_extract_dir "images" "$TMPDIR/"
set_progress 0.2

flash_image boot boot 0.4
flash_image dtbo dtbo 0.6
flash_image vendor_boot vendor_boot 0.8

rm -rf "$TMPDIR"
set_progress 1.0

ui_print " "
ui_print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
ui_print "  Done! __KERNEL_NAME__ installed successfully."
ui_print "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
ui_print " "
FLASH_EOF

sed -i \
  -e "s/__KERNEL_NAME__/$KERNEL_NAME/g" \
  -e "s/__BOOTLOADER_PREFIX__/$DEVICE_BOOTLOADER/g" \
  "$META_DIR/update-binary"
chmod +x "$META_DIR/update-binary"

(
  cd "$ZIP_DIR"
  zip -r -9 "$ZIP_PATH" images META-INF banner
)
rm -rf "$ZIP_DIR"

log_ok "GKI package created"
