#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="${GITHUB_WORKSPACE:-$(cd "$(dirname "$0")/.." && pwd)}"
SDK_DIR="${SDK_DIR:-$ROOT_DIR/sdk}"
CCACHE_DIR="${CCACHE_DIR:-$ROOT_DIR/.ccache}"

PKG_DIR="$SDK_DIR/feeds/base_root/package/kernel/mt76"
PATCH_DIR="$PKG_DIR/patches"

if [ ! -d "$PATCH_DIR" ]; then
	echo "SDK is not prepared: $PATCH_DIR does not exist" >&2
	exit 1
fi

mkdir -p "$CCACHE_DIR"

# Replace our local patches from the repository. Original OpenWrt patches
# (0063..0201) are left untouched.
find "$PATCH_DIR" -maxdepth 1 -type f \( -name '030*.patch' -o -name '031*.patch' \) -delete
cp "$ROOT_DIR"/patches/*.patch "$PATCH_DIR"/

# Match the version currently validated on the router (r7).
sed -i 's/^PKG_RELEASE:=.*/PKG_RELEASE:=7/' "$PKG_DIR/Makefile"
RELEASE=$(sed -n 's/^PKG_RELEASE:=//p' "$PKG_DIR/Makefile" | head -n1)
if [ -z "$RELEASE" ]; then
	echo "Failed to determine PKG_RELEASE" >&2
	exit 1
fi

export CCACHE_DIR

echo "Using ccache:"
if [ -x "$SDK_DIR/staging_dir/host/bin/ccache" ]; then
	"$SDK_DIR/staging_dir/host/bin/ccache" -s || true
else
	ccache -s || true
fi

cd "$SDK_DIR"
make package/feeds/base/mt76/clean V=s
make -j"$(nproc)" package/feeds/base/mt76/compile V=s

echo "Using ccache after build:"
if [ -x "$SDK_DIR/staging_dir/host/bin/ccache" ]; then
	"$SDK_DIR/staging_dir/host/bin/ccache" -s || true
else
	ccache -s || true
fi

rm -rf "$ROOT_DIR/dist"
mkdir -p "$ROOT_DIR/dist"

for name in kmod-mt76-core kmod-mt76-connac kmod-mt792x-common kmod-mt7925-common kmod-mt7925e; do
	files=( "$SDK_DIR"/bin/targets/x86/64/packages/"${name}"-*-r"${RELEASE}".apk )
	if [ ! -f "${files[0]}" ]; then
		echo "Missing built package: $name (release r$RELEASE)" >&2
		ls -lh "$SDK_DIR"/bin/targets/x86/64/packages/ >&2 || true
		exit 1
	fi
	cp "${files[0]}" "$ROOT_DIR/dist/"
done

(
	cd "$ROOT_DIR/dist"
	sha256sum *.apk > sha256sums.txt
)

echo "Built packages:"
ls -lh "$ROOT_DIR/dist"
cat "$ROOT_DIR/dist/sha256sums.txt"
