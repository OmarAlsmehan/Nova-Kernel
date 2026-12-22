#!/usr/bin/env bash
# Apply the selected non-kprobes KernelSU hook.
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
cd "$GITHUB_WORKSPACE"

HOOK="${HOOK_TYPE:-kprobes}"
mark_stage "Kernel hook patch (${HOOK})"
log_header "Kernel hook: ${HOOK}"

fetch() {
  curl --fail-with-body -L --show-error --no-progress-meter --retry 3 "$1" -o "$2"
}

apply_patch_once() {
  local url="$1" file="$RUNNER_TEMP/$2"
  if [[ -f fs/exec.c ]] && grep -q "ksu_handle_execveat" fs/exec.c; then
    log_info "Hook already present"
  else
    fetch "$url" "$file"
    patch --forward -p1 < "$file"
  fi
}

run_hook_script() {
  local url="$1" file="$RUNNER_TEMP/$2"
  fetch "$url" "$file"
  bash "$file"
}

case "$HOOK" in
  scope-min-1.6)
    apply_patch_once "${HOOK_PATCH_URL_SCOPE_MIN:?}" scope-min.patch
    ;;
  rksu)
    apply_patch_once "${HOOK_PATCH_URL_RKSU:?}" rksu.patch
    ;;
  syscall)
    run_hook_script "${HOOK_PATCH_URL_SYSCALL:?}" syscall_hook_patches.sh
    ;;
  inline)
    run_hook_script "${HOOK_PATCH_URL_INLINE:?}" susfs_inline_hook_patches.sh
    ;;
  kprobes)
    log_warn "kprobes reached patch-hook — skipping"
    ;;
  *)
    log_error "Unsupported hook: $HOOK"
    exit 1
    ;;
esac

log_ok "Hook step finished"
