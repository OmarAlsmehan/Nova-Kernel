#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
trap log_endgroup EXIT

mark_stage "Download stock images"

DEVICE="${DEVICE_IMAGE:?DEVICE_IMAGE is required}"
IMAGE_URL="${STOCK_IMAGE_URL:?STOCK_IMAGE_URL is required}"
DEST="$HOME/toolchains/images/$DEVICE"

if [[ -f "$DEST/boot.img" && -f "$DEST/vendor_boot.img" ]]; then
  log_ok "Stock images cached: $DEVICE"
  exit 0
fi

mkdir -p "$DEST"
ARCHIVE="$RUNNER_TEMP/${DEVICE}_kernel.tar"

log_group "Download and extract stock images: $DEVICE"
curl --fail-with-body -L --show-error --no-progress-meter --retry 5 --retry-delay 3 \
  --connect-timeout 20 --max-time 900 -o "$ARCHIVE" "$IMAGE_URL"

FILE_TYPE="$(file -b "$ARCHIVE")"
log_info "Archive type: $FILE_TYPE"

case "$FILE_TYPE" in
  *"POSIX tar archive"*|*"GNU tar archive"*|*"ustar archive"*)
    tar -xf "$ARCHIVE" -C "$DEST"
    ;;
  *)
    log_endgroup
    log_error "Stock image download is not a tar archive ($FILE_TYPE): $IMAGE_URL"
    exit 1
    ;;
esac
rm -f "$ARCHIVE"

shopt -s nullglob
LZ4_FILES=("$DEST"/*.lz4)
shopt -u nullglob
for image in "${LZ4_FILES[@]}"; do
  log_info "Decompressing $(basename "$image")"
  lz4 -dm --rm "$image"
done
log_endgroup

for image in boot.img vendor_boot.img; do
  [[ -f "$DEST/$image" ]] || { log_error "Missing $image for $DEVICE"; exit 1; }
done

log_ok "Stock images ready: $DEVICE"
