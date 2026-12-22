#!/usr/bin/env bash
# Shared Telegram helpers. Source after log.sh.

# Escape plain text for Telegram HTML (stdin -> stdout).
# sed is used on purpose: bash 5.2 expands "&" inside ${var//x/y} replacements.
html_escape() {
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

# Safely trim an already HTML-escaped string to at most $1 characters
# without splitting an HTML entity (&amp; / &lt; / &gt;) at the boundary.
trim_escaped_tail() {
  local max_len="$1"
  local text="$2"
  if (( ${#text} <= max_len )); then
    printf '%s' "$text"
    return 0
  fi
  text="${text: -max_len}"
  # If the slice starts mid-entity (e.g. "gt;..."), drop up to and including ";".
  if [[ "$text" =~ ^(amp|lt|gt|mp|t|p|)\; ]]; then
    text="${text#*;}"
  fi
  printf '%s' "$text"
}

# Usage: tg_post <method> <curl args...>
tg_post() {
  local method="$1"
  local response
  shift

  if ! response="$(curl --show-error --no-progress-meter --retry 3 --retry-delay 2 \
    -X POST "https://api.telegram.org/bot${TG_BOT_TOKEN}/${method}" "$@")"; then
    log_error "Telegram request failed (${method})"
    [[ -n "$response" ]] && echo "$response"
    return 1
  fi

  if [[ "$response" != *'"ok":true'* ]]; then
    log_error "Telegram API rejected ${method}. Full response:"
    echo "$response"
    return 1
  fi
}
