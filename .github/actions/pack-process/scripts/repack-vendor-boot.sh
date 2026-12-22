#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"
# Firmware lists (DEVICE_FIRMWARE) live in .github/config/nova-env.sh
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/config/nova-env.sh"
resolve_device_config "$VARIANT"

DEST="$1"
IMAGE="$2"
DTB="$3"

cp "$IMAGE" "$DEST/vendor_boot.img"
avbtool erase_footer --image "$DEST/vendor_boot.img"

TMP="$DEST/.vendor-boot-tmp"
rm -rf "$TMP"
mkdir -p "$TMP"
(
    cd "$TMP"
    magiskboot unpack -h ../vendor_boot.img || {
        rc=$?
        if (( rc != 3 )); then
            log_error "Failed to unpack vendor_boot.img (magiskboot status: $rc)"
            exit "$rc"
        fi
        log_info "vendor_boot image detected (magiskboot status 3)"
    }

    sed -Ei 's/(name=SRP[[:alnum:]]*)[0-9]{3}/\1001/' header

    rm -f dtb
    cp "$DTB" dtb

    magiskboot cpio ramdisk.cpio "extract first_stage_ramdisk/fstab.qcom fstab.qcom"
    awk 'BEGIN{OFS="\t"} /^(system|vendor|product|odm)[[:space:]]/&&!seen[$1]++ {rest=$4;for(i=5;i<=NF;i++)rest=rest"\t"$i;for(i=1;i<=3;i++)print $1,$2,(i==1?"erofs":i==2?"ext4":"f2fs"),rest;next}1' fstab.qcom > fstab.qcom.new

    declare -a CPIO_TODO=()
    CPIO_TODO+=("rm first_stage_ramdisk/fstab.qcom")
    CPIO_TODO+=("add 0644 first_stage_ramdisk/fstab.qcom fstab.qcom.new")
    CPIO_TODO+=("mkdir 0755 lib/firmware")

    added_dirs=" "
    for entry in "${DEVICE_FIRMWARE[@]}"; do
        source_file="$GITHUB_WORKSPACE/firmware/$entry"
        [[ -f "$source_file" ]] || { log_error "Missing firmware: $source_file"; exit 1; }

        target_dir="lib/firmware/$(dirname "$entry")"
        if [[ "$added_dirs" != *" $target_dir "* ]]; then
            CPIO_TODO+=("mkdir 0755 $target_dir")
            added_dirs+="$target_dir "
        fi
        CPIO_TODO+=("add 0644 lib/firmware/$entry $source_file")
    done

    CPIO_TODO+=("rm -r lib/modules")
    CPIO_TODO+=("mkdir 0755 lib/modules")

    shopt -s nullglob
    MODULE_FILES=("$MODULES_DIR"/*)
    shopt -u nullglob

    for module in "${MODULE_FILES[@]}"; do
        [[ -f "$module" ]] || continue
        CPIO_TODO+=("add 0644 lib/modules/$(basename "$module") $module")
    done

    magiskboot cpio ramdisk.cpio "${CPIO_TODO[@]}"
    magiskboot repack ../vendor_boot.img vendor_boot.img
    mv -f vendor_boot.img ../vendor_boot.img
)
rm -rf "$TMP"

log_ok "vendor_boot.img repacked"
