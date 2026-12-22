#!/usr/bin/env bash
# Run in the OpenWrt tree after installing the pinned ONU feed.
set -euo pipefail
fw=package/network/config/firewall4
src=feeds/pon_userspace/patches/firewall4/010-fw4-zone-device-flowtable.patch
dest="$fw/patches/999-onu-zone-device-flowtable.patch"
version=$(sed -n 's/^PKG_SOURCE_VERSION[[:space:]]*:*=[[:space:]]*//p' "$fw/Makefile")
if [[ "$version" == 3722eadc088c3ab81389596ca9796112b436583a ]]; then
  # resolve_offload_devices() already expands zone.device for SW and HW.
  # Remove only an identical copy left by an earlier build.
  if [[ -e "$dest" ]]; then
    cmp -s "$src" "$dest" || { echo "Unexpected patch at $dest" >&2; exit 1; }
    rm "$dest"
  fi
  echo "firewall4 $version already supports zone devices, skipping ONU backport"
else
  mkdir -p "$fw/patches"
  cp "$src" "$dest"
  echo "Installed ONU flowtable backport for firewall4 $version"
fi
