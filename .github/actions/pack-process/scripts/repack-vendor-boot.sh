#!/usr/bin/env bash
# Usage: repack-vendor-boot.sh <dest-dir> <stock-vendor_boot.img> <dtb>
# Rebuilds vendor_boot with the new DTB, an fstab that accepts erofs/ext4/f2fs,
# the device touch-screen/sensor firmware and the staged kernel modules.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

DEST="${1:?Usage: repack-vendor-boot.sh <dest-dir> <stock-vendor_boot.img> <dtb>}"
IMAGE="${2:?stock vendor_boot image is required}"
DTB="${3:?dtb is required}"
require_vars DEVICE_IMAGE MODULES_DIR GITHUB_WORKSPACE

cp "$IMAGE" "$DEST/vendor_boot.img"
avbtool erase_footer --image "$DEST/vendor_boot.img"

# For the first system/vendor/product/odm entry of an fstab, emit one line per
# filesystem type (erofs, ext4, f2fs) so any of them mounts. Other lines are
# copied unchanged. Usage: expand_fstab <input> > <output>
expand_fstab() {
  awk '
    BEGIN { OFS = "\t"; split("erofs ext4 f2fs", fs, " ") }
    /^(system|vendor|product|odm)[[:space:]]/ && !seen[$1]++ {
      rest = $4
      for (i = 5; i <= NF; i++) rest = rest "\t" $i
      for (i = 1; i <= 3; i++) print $1, $2, fs[i], rest
      next
    }
    1
  ' "$1"
}

CPIO_TODO=()

# add_firmware <subdir> <file>...
# Copies firmware/<subdir>/<file> from the repository to lib/firmware/<subdir>/ in the ramdisk.
add_firmware() {
  local subdir="$1"
  shift
  local ramdisk_dir="lib/firmware/$subdir"
  local src_dir="$GITHUB_WORKSPACE/firmware/$subdir"
  local file

  CPIO_TODO+=("mkdir 0755 $ramdisk_dir")
  for file in "$@"; do
    [[ -f "$src_dir/$file" ]] || die "Missing firmware: $src_dir/$file"
    CPIO_TODO+=("add 0644 $ramdisk_dir/$file $src_dir/$file")
  done
}

TMP="$DEST/.vendor-boot-tmp"
rm -rf "$TMP"
mkdir -p "$TMP"
(
  cd "$TMP"

  # magiskboot returns 3 for a valid vendor_boot image; accept it instead of
  # letting `set -e` abort the packaging step.
  rc=0
  magiskboot unpack -h ../vendor_boot.img || rc=$?
  case "$rc" in
    0) ;;
    3) log_info "vendor_boot image detected (magiskboot status 3)" ;;
    *) die "Failed to unpack vendor_boot.img (magiskboot status: $rc)" ;;
  esac

  sed -Ei 's/(name=SRP[[:alnum:]]*)[0-9]{3}/\1001/' header

  cp -f "$DTB" dtb

  magiskboot cpio ramdisk.cpio "extract first_stage_ramdisk/fstab.qcom fstab.qcom"
  expand_fstab fstab.qcom > fstab.qcom.new

  CPIO_TODO+=("rm first_stage_ramdisk/fstab.qcom")
  CPIO_TODO+=("add 0644 first_stage_ramdisk/fstab.qcom fstab.qcom.new")
  CPIO_TODO+=("mkdir 0755 lib/firmware")

  case "$DEVICE_IMAGE" in
    A73)
      add_firmware tsp_synaptics s3908_a73xq_boe.bin s3908_a73xq_csot.bin s3908_a73xq_sdc.bin s3908_a73xq_sdc_4th.bin
      ;;
    A52S)
      add_firmware tsp_stm fts5cu56a_a52sxq.bin
      ;;
    M52)
      add_firmware abov a96t356_m52xq.bin a96t356_m52xq_sub.bin
      add_firmware tsp_synaptics s3908_m52xq.bin s3908_m52xq_boe.bin s3908_m52xq_sdc.bin
      ;;
    *)
      die "Unsupported DEVICE_IMAGE: $DEVICE_IMAGE"
      ;;
  esac

  CPIO_TODO+=("rm -r lib/modules")
  CPIO_TODO+=("mkdir 0755 lib/modules")

  # Ship the complete module set exactly as staged by build-modules:
  # .ko files + modules.alias + modules.dep + modules.load + modules.softdep.
  shopt -s nullglob
  for module in "$MODULES_DIR"/*; do
    [[ -f "$module" ]] || continue
    CPIO_TODO+=("add 0644 lib/modules/$(basename "$module") $module")
  done

  magiskboot cpio ramdisk.cpio "${CPIO_TODO[@]}"
  magiskboot repack ../vendor_boot.img vendor_boot.img
  mv -f vendor_boot.img ../vendor_boot.img
)
rm -rf "$TMP"

log_ok "vendor_boot.img repacked"
