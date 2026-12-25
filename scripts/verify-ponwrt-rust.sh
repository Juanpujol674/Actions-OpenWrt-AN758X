#!/usr/bin/env bash
# Run from the OpenWrt source root.
set -euo pipefail

[[ -f include/rust-package.mk ]] || exit 0
ensure_links() {
  mkdir -p "$GITHUB_WORKSPACE/build-logs"
  bash "$GITHUB_WORKSPACE/scripts/ensure-rust-links.sh" "$PWD"
}

# Full builds may start without a staging tree. Cached builds have
# already prepared tools and must refresh links after cache restoration.
case "${1:?expected cached or multi}" in
  cached) ensure_links ;;
  multi)
    if ! grep -qx 'CONFIG_USE_RUST_TOOLCHAIN=y' .config; then
      # On a cold build the target directory may not exist yet. The link
      # helper only visits existing staging_dir/target-* directories.
      stage=$(make -s --no-print-directory val.STAGING_DIR)
      [[ "$stage" == "$PWD"/staging_dir/target-* ]] || {
        echo "::error::Unexpected STAGING_DIR value: $stage"
        exit 1
      }
      mkdir -p "$stage/host/bin"
      triple=$(make -s --no-print-directory val.REAL_GNU_TARGET_NAME)
      triple=${triple/openwrt/unknown}
      [[ "$triple" == aarch64-unknown-linux-* ]] || {
        echo "::error::Unexpected AN758x Rust target: $triple"
        exit 1
      }
      rustup target add "$triple"
      ensure_links
      "$stage/host/bin/cargo" --version
      echo 'pub fn probe() {}' | "$stage/host/bin/rustc" --target "$triple" \
        --crate-type lib --emit metadata -o "$RUNNER_TEMP/pon-probe.rmeta" -
    fi
    ;;
  *) echo "::error::Invalid Rust preparation mode"; exit 1 ;;
esac

# PonWrt runs cargo install --offline in a separate CARGO_HOME.
# These local feed packages ship Cargo.lock without vendored crates.
if ! grep -Eq '^CONFIG_PACKAGE_airoha-(pond|ponctl)=[ym]$' .config; then
  exit 0
fi
hostpkg=$(make -s --no-print-directory val.STAGING_DIR_HOSTPKG)
[[ "$hostpkg" == "$PWD/staging_dir/hostpkg" ]] || {
  echo "::error::Unexpected STAGING_DIR_HOSTPKG value: $hostpkg"
  exit 1
}
export CARGO_HOME="$hostpkg/cargo" CARGO_NET_RETRY=5
for package in airoha-pond airoha-ponctl; do
  grep -Eq "^CONFIG_PACKAGE_${package}=[ym]$" .config || continue
  manifest="feeds/pon_userspace/${package/airoha-pond/airoha-pon-daemons}/src/Cargo.toml"
  # Upstream sources can use their own package layout.
  if [[ "$1" == cached && ! -f "$manifest" ]]; then
    continue
  fi
  echo "Checking $manifest with CARGO_HOME=$CARGO_HOME"
  test -f "${manifest%/*}/Cargo.lock"
  cargo fetch --locked --manifest-path "$manifest"
  cargo fetch --frozen --manifest-path "$manifest"
done
