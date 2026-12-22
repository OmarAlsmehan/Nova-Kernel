#!/usr/bin/env bash
# Send a build failure report to the owner's private chat.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/telegram.sh"
# Sourced directly: the build-env step itself may be what failed.
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/config/nova-env.sh"

export LC_ALL=C.UTF-8
: "${TG_BOT_TOKEN:?Missing repository secret TG_BOT_TOKEN}"

SHORT_SHA="${GITHUB_SHA:0:7}"
COMMIT_LINK="https://github.com/${GITHUB_REPOSITORY}/commit/${GITHUB_SHA}"
RUN_LINK="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"
REF_NAME="$(printf '%s' "$GITHUB_REF_NAME" | html_escape)"

MESSAGE="❌ <b>${KERNEL_NAME} build failed</b>

📱 <b>Device:</b> <code>${VARIANT}</code>
🖥️ <b>OS:</b> ${OS:-unknown}
🌿 <b>Branch:</b> <code>${REF_NAME}</code>
🔗 <b>Commit:</b> <a href=\"${COMMIT_LINK}\">${SHORT_SHA}</a>
🛠️ <b>GitHub Run:</b> <a href=\"${RUN_LINK}\">View Run</a>"

# Telegram messages are limited to 4096 characters.
if [[ -f "$RUNNER_TEMP/build.log" ]]; then
  LOG_TAIL="$(tail -n 25 "$RUNNER_TEMP/build.log")"
  if (( ${#LOG_TAIL} > 3000 )); then
    LOG_TAIL="${LOG_TAIL: -3000}"
  fi
  LOG_TAIL="$(printf '%s' "$LOG_TAIL" | html_escape)"
  MESSAGE+=$'\n\n'"📄 <b>Compile log (last 25 lines):</b>"$'\n'"<pre>${LOG_TAIL}</pre>"
fi

tg_post sendMessage \
  --form-string "chat_id=${TG_CHAT_ID_OWNER}" \
  --form-string "text=${MESSAGE}" \
  --form-string "parse_mode=HTML"
log_ok "Failure notification sent"
