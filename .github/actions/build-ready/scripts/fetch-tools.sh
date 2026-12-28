#!/usr/bin/env bash
# Fetch magiskboot, avbtool, banner, and AnyKernel3.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"

mark_stage "Fetch helper tools"

TOOLS_DIR="${TOOLS_DIR:-$HOME/toolchains/tools}"
mkdir -p "$TOOLS_DIR"
echo "$TOOLS_DIR" >> "$GITHUB_PATH"

CURL=(curl --fail-with-body -L --show-error --no-progress-meter --retry 5 --retry-delay 3)

if [[ ! -x "$TOOLS_DIR/magiskboot" ]]; then
  log_info "Fetching magiskboot"
  MAGISK_JSON="$RUNNER_TEMP/magisk_release.json"
  "${CURL[@]}" -H "Authorization: Bearer ${GITHUB_TOKEN:?GITHUB_TOKEN is required}" \
    -o "$MAGISK_JSON" "https://api.github.com/repos/topjohnwu/Magisk/releases/latest"

  mapfile -t APK_URLS < <(grep -oE 'https://[^"]+\.apk' "$MAGISK_JSON" || true)
  APK_URL="${APK_URLS[0]:-}"
  if [[ -z "$APK_URL" ]]; then
    log_error "No APK URL found in Magisk GitHub API response:"
    cat "$MAGISK_JSON"
    exit 1
  fi

  log_info "Downloading $APK_URL"
  "${CURL[@]}" -o "$TOOLS_DIR/magisk.apk" "$APK_URL"
  unzip -p "$TOOLS_DIR/magisk.apk" 'lib/x86_64/libmagiskboot.so' > "$TOOLS_DIR/magiskboot"
  chmod +x "$TOOLS_DIR/magiskboot"
  rm -f "$TOOLS_DIR/magisk.apk" "$MAGISK_JSON"
else
  log_ok "magiskboot cached"
fi

if [[ ! -x "$TOOLS_DIR/avbtool" ]]; then
  log_info "Fetching avbtool"
  AVB_B64="$RUNNER_TEMP/avbtool.b64"
  "${CURL[@]}" -o "$AVB_B64" "${AVBTOOL_URL:?AVBTOOL_URL is required}"
  base64 --decode "$AVB_B64" > "$TOOLS_DIR/avbtool"
  chmod +x "$TOOLS_DIR/avbtool"
  rm -f "$AVB_B64"
else
  log_ok "avbtool cached"
fi

if [[ ! -f "$TOOLS_DIR/banner" ]]; then
  log_info "Fetching banner"
  "${CURL[@]}" -o "$TOOLS_DIR/banner" "${AK3_BANNER_URL:?AK3_BANNER_URL is required}"
else
  log_ok "banner cached"
fi

if [[ ! -d "$TOOLS_DIR/AnyKernel3/.git" ]]; then
  log_info "Cloning AnyKernel3"
  rm -rf "$TOOLS_DIR/AnyKernel3"
  git clone --depth=1 "${AK3_REPO:?AK3_REPO is required}" "$TOOLS_DIR/AnyKernel3"
else
  log_ok "AnyKernel3 cached"
fi
