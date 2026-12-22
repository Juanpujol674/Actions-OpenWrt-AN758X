#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p package/custom
fetch() {
  local url=$1 ref=$2 dest=$3
  git init -q "$dest"
  git -C "$dest" remote add origin "$url"
  git -C "$dest" fetch --depth 1 origin "$ref"
  git -C "$dest" checkout -q --detach FETCH_HEAD
}
install_pkg() {
  local src=$1 name=$2
  test -f "$src/Makefile"
  # Disable installed feed links before providing the same package locally.
  find package/feeds -mindepth 2 -maxdepth 2 -name "$name" -type l -delete
  rm -rf "package/custom/$name"
  cp -a "$src" "package/custom/$name"
}
# Lumen v1.2.1-r9 ships the LuCI interface and lumend in one package.
fetch https://github.com/xxosdev/luci-app-lumen.git e03c01979315e2a471328f6f27e0049990c19342 "$tmp/lumen"
rm -rf "$tmp/lumen/.git"
install_pkg "$tmp/lumen" luci-app-lumen
fetch https://github.com/vernesong/OpenClash.git e553e82e01c697aefbe1555261a503f425e00ccd "$tmp/openclash"
install_pkg "$tmp/openclash/luci-app-openclash" luci-app-openclash
fetch https://github.com/nikkinikki-org/OpenWrt-nikki.git 78e1a751d55ed0762811f054ee699049473da7b8 "$tmp/nikki"
for p in nikki luci-app-nikki mihomo-meta; do install_pkg "$tmp/nikki/$p" "$p"; done
# Download on the GitHub runner, so the flashed router needs no UI download.
python3 "${GITHUB_WORKSPACE:?}/scripts/bundle-zashboard.py"
fetch https://github.com/nikkinikki-org/OpenWrt-momo.git f177d79d88ced747c74779e2fddc1e5b50663010 "$tmp/momo"
for p in momo luci-app-momo; do install_pkg "$tmp/momo/$p" "$p"; done
# sing-box comes from the packages feed; mihomo-meta provides Nikki's mihomo.
# The legacy custom plugin loader also installs pon-status: remove the feed
# link so buildroot sees exactly one package definition.
find package/feeds -mindepth 2 -maxdepth 2 -name luci-app-pon-status -type l -delete
