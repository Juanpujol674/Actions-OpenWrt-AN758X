#!/usr/bin/env bash
# Exercise the real preparation scripts in an isolated, offline fixture.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
export GITHUB_WORKSPACE="$PWD/ci" RUNNER_TEMP="$PWD"
mkdir -p ci/scripts scripts include dl/go-mod-cache bin
export PATH="$PWD/bin:$PATH"
printf '#!/usr/bin/env bash\necho "$*" >> trace\n' > scripts/feeds
chmod +x scripts/feeds
echo 'echo firewall >> trace' > ci/scripts/prepare-onu-firewall4.sh
echo 'echo diy >> trace' > ci/diy-part1.sh
echo 'src-git-full pon_userspace original' > feeds.conf.default
USE_ONU=false bash "$repo/scripts/prepare-ponwrt-feeds.sh"
grep -qx 'src-git-full pon_userspace original' feeds.conf.default
diff -u <(printf 'update -a\ninstall -a\ndiy\n') trace
mkdir -p feeds/pon_userspace/luci-app-onu
touch feeds/pon_userspace/luci-app-onu/Makefile
: > trace
USE_ONU=true bash "$repo/scripts/prepare-ponwrt-feeds.sh"
diff -u <(printf 'update -a\ninstall -a\nfirewall\ndiy\n') trace
[[ $(grep -c ' pon_userspace ' feeds.conf.default) == 1 ]]
grep -q 'OpenWrt_ONU_CONFIG.git\^' feeds.conf.default

cat > bin/make <<'MOCK'
#!/usr/bin/env bash
case "$*" in
  "download -j4"|"download -j8") echo try >> tries; [[ $(wc -l < tries) -gt 1 && ! -f fail ]] ;;
  *val.STAGING_DIR_HOSTPKG) echo "$PWD/staging_dir/hostpkg" ;;
  *val.STAGING_DIR) echo "$PWD/staging_dir/target-test" ;;
  *val.REAL_GNU_TARGET_NAME) echo aarch64-openwrt-linux-musl ;;
  *) exit 2 ;;
esac
MOCK
printf '#!/usr/bin/env bash\nexit 0\n' > bin/sleep
chmod +x bin/make bin/sleep
touch dl/go-mod-cache/source dl/broken
bash "$repo/scripts/download-ponwrt.sh" 4
[[ $(wc -l < tries) == 2 && -f dl/go-mod-cache/source && ! -e dl/broken ]]
: > tries
touch fail
if bash "$repo/scripts/download-ponwrt.sh" 8 > retry.log 2>&1; then exit 1; fi
grep -q "failed after 3 attempts" retry.log
[[ $(wc -l < tries) == 3 ]]
rm fail

cat > bin/cargo <<'MOCK'
#!/usr/bin/env bash
[[ "$1" == --version ]] && exit 0
[[ "$CARGO_HOME" == "$PWD/staging_dir/hostpkg/cargo" && "$1" == fetch && -f "$4" ]] || exit 2
echo "$2" >> calls
if [[ "$2" == --frozen && -f fail ]]; then exit 101; fi
MOCK
printf '#!/usr/bin/env bash\n[[ "$*" == "target add aarch64-unknown-linux-musl" ]]\n' > bin/rustup
printf '#!/usr/bin/env bash\ngrep -q probe\n' > bin/rustc
chmod +x bin/{cargo,rustc,rustup}
cat > ci/scripts/ensure-rust-links.sh <<'MOCK'
set -e
echo links >> trace
for f in cargo rustc; do cp "bin/$f" "staging_dir/target-test/host/bin/$f"; done
MOCK
rust="$repo/scripts/verify-ponwrt-rust.sh"
bash "$rust" multi
[[ ! -e calls ]]
touch include/rust-package.mk
for dir in airoha-pon-daemons airoha-ponctl; do
  mkdir -p "feeds/pon_userspace/$dir/src"
  touch "feeds/pon_userspace/$dir/src/Cargo."{toml,lock}
done
printf 'CONFIG_PACKAGE_airoha-pond=y\nCONFIG_PACKAGE_airoha-ponctl=y\n' > .config
for mode in multi cached; do
  : > calls
  bash "$rust" "$mode"
  diff -u <(printf '%s\n' --locked --frozen --locked --frozen) calls
done
[[ $(grep -c '^links$' trace) == 2 ]]
touch fail
if bash "$rust" multi; then exit 1; else [[ $? == 101 ]]; fi
echo 'Shared preparation checks passed'
