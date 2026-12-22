#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$GITHUB_WORKSPACE/.github/lib/log.sh"

resolve_build_type() {
    if [[ "${KERNELSU_ENABLED:-false}" == "true" ]]; then
        BUILD_TYPE=KSU
    else
        BUILD_TYPE=GKI
    fi
    export BUILD_TYPE
}

resolve_package_paths() {
    : "${OUT_DIR:?OUT_DIR is required}"
    : "${VARIANT:?VARIANT is required}"
    : "${DEVICE_IMAGE:?DEVICE_IMAGE is required}"
    : "${TC_DIR:?TC_DIR is required}"

    PACKAGE_BASE="$TC_DIR/${KERNEL_NAME:?KERNEL_NAME is required}/$DEVICE_IMAGE/$BUILD_TYPE"
    MODULES_DIR="${MODULES_DIR:-$PACKAGE_BASE/modules}"
    export PACKAGE_BASE MODULES_DIR
    mkdir -p "$PACKAGE_BASE"
}

get_ksu_version() {
    local cmd="$OUT_DIR/drivers/kernelsu/.ksu.o.cmd"
    if [[ "$BUILD_TYPE" == "KSU" && -f "$cmd" ]] && [[ "$(<"$cmd")" =~ -DKSU_VERSION=([0-9]+) ]]; then
        echo "-${BASH_REMATCH[1]}"
    fi
}

make_zip_name() {
    local ksu_ver
    ksu_ver="$(get_ksu_version)"
    ZIP_NAME="${KERNEL_NAME}_${OS}_$(date +%Y%m%d-%H%M)_${BUILD_TYPE}${ksu_ver}_${VARIANT}.zip"
    export ZIP_NAME
}
