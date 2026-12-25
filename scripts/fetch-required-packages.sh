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
fetch https://github.com/nikkinikki-org/OpenWrt-nikki.git 78e1a751d55ed0762811f054ee699049473da7b8 "$tmp/nikki"
for p in nikki luci-app-nikki mihomo-meta; do install_pkg "$tmp/nikki/$p" "$p"; done
# Download on the GitHub runner, so the flashed router needs no UI download.
python3 "${GITHUB_WORKSPACE:?}/scripts/bundle-zashboard.py"
# AutoReboot is installed by the ImmortalWrt LuCI feed.
fetch https://github.com/VIKINGYFY/packages.git a3b0542d7c693a7fc6707fd959462ceb28693e09 "$tmp/viking"
for p in gecoosac luci-app-gecoosac luci-app-wolultra; do
  install_pkg "$tmp/viking/$p" "$p"
done

# Both NATMapT packages have a .prepare.sh which reads the Git remote.
fetch https://github.com/muink/openwrt-natmapt.git fe400b02fa6775b2ed36449659e968eaa46ffa37 "$tmp/natmapt"
fetch https://github.com/muink/luci-app-natmapt.git d2eff813446dc4602f9732522c318eeee0d92143 "$tmp/luci-app-natmapt"
for p in natmapt luci-app-natmapt; do
  install_pkg "$tmp/$p" "$p"
done

# xxxpush uses the same package names as the previous ZMesh controller.
if [[ "${ADD_ZMESH:-true}" == true ]]; then
  fetch https://github.com/xxxpush/xxmesh.git 28465e640a1cb16a3d420ba36717b3588cd6be2e "$tmp/xxmesh"
  fetch https://github.com/xxxpush/xxmesh-agent.git c28b8aa9c929a401bcf601a1bfad7a1b29044ba6 "$tmp/xxmesh-agent"
  for p in zmesh luci-app-zmesh; do install_pkg "$tmp/xxmesh/$p" "$p"; done
  install_pkg "$tmp/xxmesh-agent/zmesh-agent" zmesh-agent
fi

# The legacy custom plugin loader also installs pon-status: remove the feed
# link so buildroot sees exactly one package definition.
find package/feeds -mindepth 2 -maxdepth 2 -name luci-app-pon-status -type l -delete
