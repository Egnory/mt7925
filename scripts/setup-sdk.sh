#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="${GITHUB_WORKSPACE:-$(cd "$(dirname "$0")/.." && pwd)}"
SDK_DIR="${SDK_DIR:-$ROOT_DIR/sdk}"
CCACHE_DIR="${CCACHE_DIR:-$ROOT_DIR/.ccache}"

SDK_URL="${SDK_URL:-https://downloads.openwrt.org/releases/25.12.6/targets/x86/64/openwrt-sdk-25.12.6-x86-64_gcc-14.3.0_musl.Linux-x86_64.tar.zst}"
SDK_SHA256="${SDK_SHA256:-1864152619092e781fa36a401960c8e9ae42d6a364c44ee5f0b197ca5f3c0fcc}"

if [ -f "$SDK_DIR/feeds/base_root/package/kernel/mt76/Makefile" ]; then
	echo "SDK already prepared at $SDK_DIR"
	exit 0
fi

rm -rf "$SDK_DIR"
mkdir -p "$SDK_DIR" "$CCACHE_DIR"

TARBALL=/tmp/openwrt-sdk-25.12.6.tar.zst
echo "Downloading OpenWrt SDK 25.12.6..."
curl -fL --retry 3 --retry-delay 5 --connect-timeout 30 -o "$TARBALL" "$SDK_URL"
echo "$SDK_SHA256  $TARBALL" | sha256sum -c -

echo "Extracting OpenWrt SDK..."
tar --zstd -xf "$TARBALL" -C "$SDK_DIR" --strip-components=1
rm -f "$TARBALL"

cd "$SDK_DIR"

# The SDK ships with every package defaulting to =m. Switch those defaults to
# =n so make defconfig only selects kmod-mt7925e and its real dependencies.
sed -i -e $'s/^\tdefault m$/\tdefault n/' Config-build.in

cp feeds.conf.default feeds.conf
./scripts/feeds update base
./scripts/feeds install -p base -a

cat > .config <<EOF
CONFIG_TARGET_x86=y
CONFIG_TARGET_x86_64=y
CONFIG_TARGET_BOARD="x86"
CONFIG_TARGET_SUBTARGET="64"
CONFIG_ALL=n
CONFIG_ALL_KMODS=n
CONFIG_ALL_NONSHARED=n
CONFIG_CCACHE=y
CONFIG_CCACHE_DIR="$CCACHE_DIR"
CONFIG_PACKAGE_kmod-mt7925e=m
EOF

make defconfig
echo "SDK prepared at $SDK_DIR"
