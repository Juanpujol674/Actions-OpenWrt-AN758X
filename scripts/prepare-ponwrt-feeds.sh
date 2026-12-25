#!/usr/bin/env bash
# Run from the OpenWrt source root.
set -euo pipefail

if [[ -n "${FEEDS_CONF:-}" && -f "$GITHUB_WORKSPACE/$FEEDS_CONF" ]]; then
  cp "$GITHUB_WORKSPACE/$FEEDS_CONF" feeds.conf.default
fi
case "${USE_ONU:?set USE_ONU to true or false}" in
  true)
    sed -i '/^src-git\(-full\)\? pon_userspace /d' feeds.conf.default
    echo 'src-git pon_userspace https://github.com/naoki66/OpenWrt_ONU_CONFIG.git^3cb13560459f1d51136dac662baa1f399028b2b4' >> feeds.conf.default
    ;;
  false) ;; # Keep the source tree's original feed.
  *) echo "::error::Invalid USE_ONU value"; exit 1 ;;
esac

./scripts/feeds update -a
./scripts/feeds install -a
if [[ "$USE_ONU" == true ]]; then
  test -f feeds/pon_userspace/luci-app-onu/Makefile
  bash "$GITHUB_WORKSPACE/scripts/prepare-onu-firewall4.sh"
fi

# DIY replaces installed symlinks, so it must run after feeds install.
bash "$GITHUB_WORKSPACE/${DIY_P1_SH:-diy-part1.sh}"
