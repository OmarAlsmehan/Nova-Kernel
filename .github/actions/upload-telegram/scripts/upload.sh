#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/telegram.sh"

# Count characters, not bytes, so truncation never splits Arabic or emoji.
export LC_ALL=C.UTF-8

# Telegram captions are limited to 1024 characters; the rest is for the fixed lines.
MAX_CHANGELOG=700

: "${TG_BOT_TOKEN:?Missing repository secret TG_BOT_TOKEN}"
: "${ZIP_PATH:?ZIP_PATH is required}"

case "$RELEASE_TYPE" in
  selftest) TG_CHAT_ID="$TG_CHAT_ID_SELFTEST" ;;
  beta)     TG_CHAT_ID="$TG_CHAT_ID_BETA" ;;
  stable)   TG_CHAT_ID="$TG_CHAT_ID_STABLE" ;;
  *) log_error "Unknown release type: $RELEASE_TYPE"; exit 1 ;;
esac

SHORT_SHA="${GITHUB_SHA:0:7}"
COMMIT_LINK="https://github.com/${GITHUB_REPOSITORY}/commit/${GITHUB_SHA}"
RUN_LINK="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"

KSU_LINE=""
MANAGER_LINE=""

if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
  KSU_DRIVER_VER=""
  KSU_CMD_FILE="$OUT_DIR/drivers/kernelsu/.ksu.o.cmd"
  if [[ ! -f "$KSU_CMD_FILE" && -d "$OUT_DIR/drivers/kernelsu" ]]; then
    mapfile -t CMD_FILES < <(find "$OUT_DIR/drivers/kernelsu" -maxdepth 2 -name '.*.o.cmd')
    KSU_CMD_FILE="${CMD_FILES[0]:-}"
  fi
  if [[ -f "$KSU_CMD_FILE" ]] && [[ "$(<"$KSU_CMD_FILE")" =~ -DKSU_VERSION=([0-9]+) ]]; then
    KSU_DRIVER_VER="${BASH_REMATCH[1]}"
  fi

  if [[ -n "$KSU_DRIVER_VER" ]]; then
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

# Build bullets from raw text, truncate, then escape (never cuts an HTML entity).
CHANGELOG="${CHANGELOG//$'\r'/}"
BULLETS=""
while IFS= read -r line || [[ -n "$line" ]]; do
  [[ -n "$line" ]] || continue
  BULLETS+="● ${line}"$'\n'
done <<< "$CHANGELOG"
BULLETS="${BULLETS%$'\n'}"
[[ -n "$BULLETS" ]] || BULLETS="● No changelog provided"
if (( ${#BULLETS} > MAX_CHANGELOG )); then
  BULLETS="${BULLETS:0:MAX_CHANGELOG}…"
fi
BULLETS="$(printf '%s' "$BULLETS" | html_escape)"

CAPTION="$(cat <<CAPTION_EOF
🚀 <b>${KERNEL_NAME:?}</b> — <code>${VARIANT}</code>
━━━━━━━━━━━━━━━━━━━━

🖥️ <b>OS:</b> ${OS:?}${KSU_LINE}
🏷️ <b>Release:</b> ${RELEASE_TYPE}

📝 <b>Changelog:</b>
<blockquote>${BULLETS}</blockquote>

🔗 <b>Commit:</b> <a href="${COMMIT_LINK}">${SHORT_SHA}</a>${MANAGER_LINE}
🛠️ <b>GitHub Run:</b> <a href="${RUN_LINK}">View Run</a>
CAPTION_EOF
)"

TG_ARGS=(
  -F "chat_id=${TG_CHAT_ID}"
  -F "document=@${ZIP_PATH};filename=${ZIP_NAME}"
  --form-string "caption=${CAPTION}"
  --form-string "parse_mode=HTML"
)

# Only the stable group uses forum topics.
if [[ "$RELEASE_TYPE" == "stable" ]]; then
  TG_ARGS+=(-F "message_thread_id=${TG_THREAD_ID:?No Telegram topic for $VARIANT}")
fi

log_info "Uploading ${ZIP_NAME} (${RELEASE_TYPE} -> ${TG_CHAT_ID})"
tg_post sendDocument "${TG_ARGS[@]}"
log_ok "Telegram upload finished: ${ZIP_NAME}"
