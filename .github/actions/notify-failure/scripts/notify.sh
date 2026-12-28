#!/usr/bin/env bash
# Send a build failure report to the owner's private Telegram chat.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/telegram.sh"
# Source directly in case build-env itself is the step that failed.
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/config/nova-env.sh"

export LC_ALL=C.UTF-8
: "${TG_BOT_TOKEN:?Missing repository secret TG_BOT_TOKEN}"

SHORT_SHA="${GITHUB_SHA:0:7}"
COMMIT_LINK="https://github.com/${GITHUB_REPOSITORY}/commit/${GITHUB_SHA}"
RUN_LINK="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"
REF_NAME="$(printf '%s' "$GITHUB_REF_NAME" | html_escape)"

FAILED_STAGE="Unknown"
if [[ -f "$RUNNER_TEMP/current_stage.txt" ]]; then
  FAILED_STAGE="$(cat "$RUNNER_TEMP/current_stage.txt")"
fi
FAILED_STAGE="$(printf '%s' "$FAILED_STAGE" | html_escape)"

MESSAGE="❌ <b>${KERNEL_NAME} build failed</b>

📱 <b>Device:</b> <code>${VARIANT}</code>
🖥️ <b>OS:</b> ${OS:-unknown}
📍 <b>Stage:</b> <code>${FAILED_STAGE}</code>
🌿 <b>Branch:</b> <code>${REF_NAME}</code>
🔗 <b>Commit:</b> <a href=\"${COMMIT_LINK}\">${SHORT_SHA}</a>
🛠️ <b>GitHub Run:</b> <a href=\"${RUN_LINK}\">View Run</a>"

# Telegram sendMessage max length is 4096 characters; budget safely AFTER escaping.
if [[ -f "$RUNNER_TEMP/build.log" ]]; then
  LOG_HEADER=$'\n\n'"📄 <b>Compile log (last 25 lines):</b>"$'\n'"<pre>"
  LOG_FOOTER="</pre>"
  BUDGET=$(( 4000 - ${#MESSAGE} - ${#LOG_HEADER} - ${#LOG_FOOTER} ))
  if (( BUDGET > 100 )); then
    RAW_TAIL="$(tail -n 25 "$RUNNER_TEMP/build.log")"
    ESCAPED_TAIL="$(printf '%s' "$RAW_TAIL" | html_escape)"
    SAFE_TAIL="$(trim_escaped_tail "$BUDGET" "$ESCAPED_TAIL")"
    MESSAGE+="${LOG_HEADER}${SAFE_TAIL}${LOG_FOOTER}"
  fi
fi

tg_post sendMessage \
  --form-string "chat_id=${TG_CHAT_ID_OWNER}" \
  --form-string "text=${MESSAGE}" \
  --form-string "parse_mode=HTML"
log_ok "Failure notification sent"
