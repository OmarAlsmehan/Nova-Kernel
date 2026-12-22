#!/usr/bin/env bash
# shellcheck disable=SC2034  # values are consumed by the scripts that source this file
# ============================================================
# NovaKernel — centralized build configuration
# Edit values HERE. One variable per line, nothing packed.
# Loaded once by .github/actions/build-env (first step) and
# exported to $GITHUB_ENV for every later step in the job.
# ============================================================

# ── Project ───────────────────────────────────────────────
KERNEL_NAME="NovaKernel"

# ── Toolchain ─────────────────────────────────────────────
CLANG_VERSION="neutron-clang-06092026"
CLANG_URL="https://github.com/Neutron-Toolchains/clang-build-catalogue/releases/download/06092026/neutron-clang-06092026.tar.zst"

# ── External tool / patch sources ────────────────────────
AVBTOOL_URL="https://android.googlesource.com/platform/external/avb/+/refs/heads/main/avbtool.py?format=TEXT"
KSU_SETUP_URL="https://raw.githubusercontent.com/tiann/KernelSU/main/kernel/setup.sh"
NOMOUNT_SETUP_URL="https://raw.githubusercontent.com/maxsteeel/nomount/refs/heads/dev/kernel/setup.sh"
BACKPORT_PATCH_URL="https://raw.githubusercontent.com/cyberc3dr/nGKI_Kernel_Build/refs/heads/rebase/Patches/backport_patches.sh"
HOOK_PATCH_URL_SCOPE_MIN="https://raw.githubusercontent.com/OmarAlsmehan/Random-stuff/e2dca691b866415c8ec59f306536f59c633be8e7/scope-min-manual-hook.1.6-5.4.patch"
HOOK_PATCH_URL_RKSU="https://raw.githubusercontent.com/rksuorg/kernel_patches/refs/heads/master/manual_hook/kernel-4.19_5.4.patch"
HOOK_PATCH_URL_SYSCALL="https://raw.githubusercontent.com/JackA1ltman/NonGKI_Kernel_Build_2nd/refs/heads/mainline/Patches/syscall_hook_patches.sh"
HOOK_PATCH_URL_INLINE="https://raw.githubusercontent.com/JackA1ltman/NonGKI_Kernel_Build_2nd/refs/heads/mainline/Patches/susfs_inline_hook_patches.sh"

# ── AnyKernel3 ────────────────────────────────────────────
AK3_REPO="https://github.com/OmarAlsmehan/AnyKernel3.git"
AK3_BANNER_URL="https://raw.githubusercontent.com/OmarAlsmehan/AnyKernel3/refs/heads/master/banner"

# ── DTB (confirmed identical across all three devices) ────
DTB_NAME="yupik.dtb"

# ── Telegram ──────────────────────────────────────────────
TG_CHAT_ID_OWNER="6175587431"
TG_CHAT_ID_SELFTEST="6175587431"
TG_CHAT_ID_BETA="-1003772496305"
TG_CHAT_ID_STABLE="-1005994279467"

# ── Per-device settings ───────────────────────────────────
# Usage: resolve_device_config <variant>
# Needs GITHUB_WORKSPACE (kernel source root) to detect OS and DEFCONFIG.
# DEVICE_FIRMWARE: files added to vendor_boot, relative to firmware/.
resolve_device_config() {
  local variant="$1"
  local configs="$GITHUB_WORKSPACE/arch/arm64/configs"

  case "$variant" in
    a73xq)
      DEVICE_IMAGE="A73"
      STOCK_IMAGE_URL="https://github.com/nicodotgit/proprietary_vendor_samsung_a73xq/releases/download/A736BXXSAGZA1_ODM/A736BXXSAGZA1_kernel.tar"
      TG_THREAD_ID="3"
      BOOTLOADER_PATTERN="A736"
      DEVICE_FIRMWARE=(
        "tsp_synaptics/s3908_a73xq_boe.bin"
        "tsp_synaptics/s3908_a73xq_csot.bin"
        "tsp_synaptics/s3908_a73xq_sdc.bin"
        "tsp_synaptics/s3908_a73xq_sdc_4th.bin"
      )
      ;;
    a52sxq)
      DEVICE_IMAGE="A52S"
      STOCK_IMAGE_URL="https://github.com/RisenID/proprietary_vendor_samsung_a52sxq/releases/download/A528BXXUAGXK8_BTU/A528BXXUAGXK8_kernel.tar"
      TG_THREAD_ID="5"
      BOOTLOADER_PATTERN="A528"
      DEVICE_FIRMWARE=(
        "tsp_stm/fts5cu56a_a52sxq.bin"
      )
      ;;
    m52xq)
      DEVICE_IMAGE="M52"
      STOCK_IMAGE_URL="https://github.com/Mesa-Labs-Archive/proprietary_vendor_samsung_m52xq/releases/download/M526BXXS4CWL2_ZTO/M526BXXS4CWL2_kernel.tar"
      TG_THREAD_ID="4"
      BOOTLOADER_PATTERN="M526"
      DEVICE_FIRMWARE=(
        "abov/a96t356_m52xq.bin"
        "abov/a96t356_m52xq_sub.bin"
        "tsp_synaptics/s3908_m52xq.bin"
        "tsp_synaptics/s3908_m52xq_boe.bin"
        "tsp_synaptics/s3908_m52xq_sdc.bin"
      )
      ;;
    *)
      echo "::error::Unknown device variant: $variant"
      exit 1
      ;;
  esac

  # OS and defconfig are detected from the kernel tree.
  if [[ -f "$configs/lineage-${variant}_defconfig" ]]; then
    OS="AOSP"
    DEFCONFIG="lineage-${variant}_defconfig"
  elif [[ -f "$configs/${variant}_defconfig" ]]; then
    OS="OneUI"
    DEFCONFIG="${variant}_defconfig"
  else
    echo "::error::No defconfig for ${variant}. Checked: $configs/lineage-${variant}_defconfig and $configs/${variant}_defconfig"
    exit 1
  fi
}
