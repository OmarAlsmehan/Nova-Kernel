#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/telegram.sh"

# Count UTF-8 characters (not bytes) so truncation never splits Arabic or emoji.
export LC_ALL=C.UTF-8

mark_stage "Upload to Telegram"

: "${TG_BOT_TOKEN:?Missing repository secret TG_BOT_TOKEN}"
: "${ZIP_PATH:?ZIP_PATH is required}"
: "${ZIP_NAME:?ZIP_NAME is required}"

case "$RELEASE_TYPE" in
  selftest) TG_CHAT_ID="${TG_CHAT_ID_SELFTEST:?}" ;;
  beta)     TG_CHAT_ID="${TG_CHAT_ID_BETA:?}" ;;
  stable)   TG_CHAT_ID="${TG_CHAT_ID_STABLE:?}" ;;
  *) log_error "Unknown release type: $RELEASE_TYPE"; exit 1 ;;
esac

SHORT_SHA="${GITHUB_SHA:0:7}"
COMMIT_LINK="https://github.com/${GITHUB_REPOSITORY}/commit/${GITHUB_SHA}"
RUN_LINK="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"

KSU_LINE=""
MANAGER_LINE=""
if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
  if [[ -n "${KSU_DRIVER_VER:-}" ]]; then
    KSU_LINE=$'\n'"🧩 <b>KernelSU:</b> <code>${KSU_DRIVER_VER}</code>"
  else
    KSU_LINE=$'\n'"🧩 <b>KernelSU:</b> Yes"
  fi

  KSU_LINK="${KSU_REPO:-}"
  KSU_LINK="${KSU_LINK%.git}"
  if [[ -n "$KSU_LINK" ]]; then
    KSU_LINK="$(printf '%s' "$KSU_LINK" | html_escape)"
    MANAGER_LINE=$'\n'"⬇️ <b>Manager:</b> <a href=\"${KSU_LINK}\">Link</a>"
  fi
fi

RELEASE_LINE=""
if [[ -n "${RELEASE_URL:-}" ]]; then
  SAFE_REL_URL="$(printf '%s' "$RELEASE_URL" | html_escape)"
  RELEASE_LINE=$'\n'"📦 <b>GitHub Release:</b> <a href=\"${SAFE_REL_URL}\">Download / SHA256</a>"
fi

# Format raw changelog lines into bullets before escaping.
RAW_CHANGELOG="${CHANGELOG//$'\r'/}"
RAW_BULLETS=""
while IFS= read -r line || [[ -n "$line" ]]; do
  [[ -n "$line" ]] || continue
  RAW_BULLETS+="● ${line}"$'\n'
done <<< "$RAW_CHANGELOG"
RAW_BULLETS="${RAW_BULLETS%$'\n'}"
[[ -n "$RAW_BULLETS" ]] || RAW_BULLETS="● No changelog provided"

build_caption() {
  local escaped_bullets="$1"
  cat <<CAPTION_EOF
🚀 <b>${KERNEL_NAME:?}</b> — <code>${VARIANT:?}</code>
━━━━━━━━━━━━━━━━━━━━

🖥️ <b>OS:</b> ${OS:?}${KSU_LINE}
🏷️ <b>Release:</b> ${RELEASE_TYPE}

📝 <b>Changelog:</b>
<blockquote>${escaped_bullets}</blockquote>

🔗 <b>Commit:</b> <a href="${COMMIT_LINK}">${SHORT_SHA}</a>${MANAGER_LINE}${RELEASE_LINE}
🛠️ <b>GitHub Run:</b> <a href="${RUN_LINK}">View Run</a>
CAPTION_EOF
}

# Guarantee final escaped caption fits strictly inside Telegram's 1024-char limit.
CAP_LEN=700
while true; do
  if (( ${#RAW_BULLETS} > CAP_LEN )); then
    CLIPPED="${RAW_BULLETS:0:CAP_LEN}…"
  else
    CLIPPED="$RAW_BULLETS"
  fi
  ESCAPED_BULLETS="$(printf '%s' "$CLIPPED" | html_escape)"
  CAPTION="$(build_caption "$ESCAPED_BULLETS")"
  if (( ${#CAPTION} <= 1024 || CAP_LEN <= 60 )); then
    break
  fi
  CAP_LEN=$(( CAP_LEN - 80 ))
done

TG_ARGS=(
  -F "chat_id=${TG_CHAT_ID}"
  -F "document=@${ZIP_PATH};filename=${ZIP_NAME}"
  --form-string "caption=${CAPTION}"
  --form-string "parse_mode=HTML"
)

if [[ "$RELEASE_TYPE" == "stable" ]]; then
  TG_ARGS+=(-F "message_thread_id=${TG_THREAD_ID:?No Telegram topic configured for $VARIANT}")
fi

log_info "Uploading ${ZIP_NAME} (${RELEASE_TYPE} -> ${TG_CHAT_ID})"
tg_post sendDocument "${TG_ARGS[@]}"
log_ok "Telegram upload finished: ${ZIP_NAME}"
