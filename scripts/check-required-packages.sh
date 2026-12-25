#!/usr/bin/env bash
set -euo pipefail
missing=0
required=(
  luci-app-lumen luci-app-nikki
  luci-app-autoreboot luci-app-gecoosac gecoosac
  luci-app-natmapt natmapt luci-app-wolultra etherwake
  zmeshd-ir zmeshd zmesh-ctl luci-app-zmesh zmesh-agent
)
# Multi-profile and upstream batch builds validate their own ONU/device choices.
if [[ "${1:-}" != --common ]]; then
  required+=(
    kmod-usb-net kmod-usb-net-rndis kmod-usb-net-cdc-ether kmod-usb-net-cdc-ncm
    kmod-usb-net-huawei-cdc-ncm kmod-usb-wdm
    luci-app-onu airoha-pond airoha-ponctl airoha-pon-debug
  )
fi
for p in momo luci-app-momo luci-app-openclash igmpproxy luci-app-igmpproxy; do
  if grep -Eq "^CONFIG_PACKAGE_${p}=[ym]$" .config; then
    echo "::error::Unexpected package enabled after defconfig: $p"
    missing=1
  fi
done
for p in "${required[@]}"; do
  if ! grep -qx "CONFIG_PACKAGE_${p}=y" .config; then
    echo "::error::Required package missing after defconfig: $p"
    missing=1
  fi
done
exit "$missing"
