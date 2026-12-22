#!/usr/bin/env bash
set -euo pipefail
# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"
cd "$GITHUB_WORKSPACE"

mark_stage "Apply KernelSU configuration"

CONFIG="$OUT_DIR/.config"
[[ -f "$CONFIG" ]] || { log_error "Missing $CONFIG"; exit 1; }

if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
  scripts/config --file "$CONFIG" --enable CONFIG_KSU
  case "${HOOK_TYPE:-kprobes}" in
    kprobes)
      scripts/config --file "$CONFIG" --enable CONFIG_KSU_KPROBES_HOOK
      ;;
    scope-min-1.6|rksu|syscall)
      scripts/config --file "$CONFIG" --enable CONFIG_KSU_MANUAL_HOOK
      ;;
    inline)
      scripts/config --file "$CONFIG" --enable CONFIG_KSU_SUSFS
      ;;
    *)
      log_error "Unsupported hook type: ${HOOK_TYPE}"
      exit 1
      ;;
  esac
fi

scripts/config --file "$CONFIG" --set-str LOCALVERSION ""
scripts/config --file "$CONFIG" --disable LOCALVERSION_AUTO

log_ok "Final kernel configuration prepared"
