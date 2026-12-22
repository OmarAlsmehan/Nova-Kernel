#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
trap log_endgroup EXIT

mark_stage "Download compiler"

TOOLCHAIN_DIR="$HOME/toolchains/$CLANG_VERSION"
BIN="$TOOLCHAIN_DIR/bin"
ARCHIVE="$RUNNER_TEMP/${CLANG_VERSION}-clang.archive"

mkdir -p "$TOOLCHAIN_DIR"
echo "$BIN" >> "$GITHUB_PATH"

if [[ -x "$BIN/clang" ]]; then
  log_ok "Clang cache is ready: ${CLANG_VERSION}"
  exit 0
fi

log_group "Download and extract ${CLANG_VERSION}"
rm -f "$ARCHIVE"
curl --fail-with-body -L --show-error --no-progress-meter --retry 5 --retry-delay 3 \
  --connect-timeout 20 --max-time 1800 -o "$ARCHIVE" "$CLANG_URL"

FILE_TYPE="$(file -b "$ARCHIVE")"
log_info "Archive type: $FILE_TYPE"

case "$FILE_TYPE" in
  *"Zstandard compressed data"*)
    tar --use-compress-program=unzstd -xf "$ARCHIVE" -C "$TOOLCHAIN_DIR"
    ;;
  *"XZ compressed data"*)
    tar -xJf "$ARCHIVE" -C "$TOOLCHAIN_DIR"
    ;;
  *"gzip compressed data"*)
    tar -xzf "$ARCHIVE" -C "$TOOLCHAIN_DIR"
    ;;
  *"bzip2 compressed data"*)
    tar -xjf "$ARCHIVE" -C "$TOOLCHAIN_DIR"
    ;;
  *"POSIX tar archive"*|*"GNU tar archive"*|*"ustar archive"*)
    tar -xf "$ARCHIVE" -C "$TOOLCHAIN_DIR"
    ;;
  *"Zip archive data"*)
    unzip "$ARCHIVE" -d "$TOOLCHAIN_DIR"
    ;;
  *)
    log_endgroup
    log_error "Unsupported compiler archive format: $FILE_TYPE"
    exit 1
    ;;
esac

rm -f "$ARCHIVE"
log_endgroup

if [[ ! -x "$BIN/clang" ]]; then
  log_error "clang not found after extraction (expected: $BIN/clang)"
  find "$TOOLCHAIN_DIR" -maxdepth 3 -type f
  exit 1
fi

log_ok "Clang ready: ${CLANG_VERSION}"
