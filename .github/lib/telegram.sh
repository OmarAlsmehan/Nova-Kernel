#!/usr/bin/env bash
# Shared Telegram helpers. Source after log.sh.

# Escape text for Telegram HTML (stdin -> stdout).
# sed is used on purpose: bash 5.2 expands "&" inside ${var//x/y} replacements.
html_escape() {
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

# Usage: tg_post <method> <curl args...>
tg_post() {
  local method="$1"
  local response
  shift

  if ! response="$(curl --show-error --no-progress-meter -X POST \
    "https://api.telegram.org/bot${TG_BOT_TOKEN}/${method}" "$@")"; then
    log_error "Telegram request failed (curl error above)"
    echo "$response"
    return 1
  fi

  if [[ "$response" != *'"ok":true'* ]]; then
    log_error "Telegram API rejected the request. Full response:"
    echo "$response"
    return 1
  fi
}
