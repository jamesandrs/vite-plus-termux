#!/usr/bin/env bash
set -euo pipefail
# package.sh — package the built artifacts under $DIST_DIR:
#   vite-plus_<ver>_aarch64.deb                   (apt)
#   vite-plus-<ver>-aarch64.pkg.tar.xz            (termux-pacman)
#   vite-plus-<ver>.tgz                           (npm, binding injected)
# Asset filenames carry the plain upstream version; PKGREL lives
# only in the .deb Version / pacman pkgver inside the packages, so
# installer --direct can derive asset names from the release tag.
#   SHA256SUMS                                    (all three)
#
# Package-manager formats for the global vp/vpr/vpx binaries (runtime
# dep: nodejs — vp delegates to the project-local vite-plus, which
# runs on Node). The npm tarball is the project-local half; it is not
# a duplicate of the packages. All archives validated before shipping.
source "$(dirname "$0")/lib/common.sh"

bin="$ARTIFACT_DIR/vp"
[[ -x "$bin" ]] || die "built vp missing: $bin (run scripts/build.sh)"
"$ROOT_DIR/scripts/verify-artifact.sh" "$bin"
require_cmd dpkg-deb

mkdir -p "$DIST_DIR"
version_suffix="$VITE_PLUS_VERSION"
[[ "$PKGREL" != "1" ]] && version_suffix="$VITE_PLUS_VERSION-$PKGREL"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

# --- Termux .deb (apt) ---
deb_root="$stage/deb"
mkdir -p "$deb_root/DEBIAN" "$deb_root$TERMUX_PREFIX/bin"
find "$deb_root" -type d -exec chmod 755 {} +
install -m755 "$bin" "$deb_root$TERMUX_PREFIX/bin/vp"
ln -s vp "$deb_root$TERMUX_PREFIX/bin/vpr"
ln -s vp "$deb_root$TERMUX_PREFIX/bin/vpx"
installed_kb=$(( ($(stat -c%s "$bin" 2>/dev/null || stat -f%z "$bin") + 1023) / 1024 ))
cat >"$deb_root/DEBIAN/control" <<EOF2
Package: $PKG_NAME
Version: $version_suffix
Architecture: aarch64
Maintainer: $MAINTAINER
Section: utils
Priority: optional
Installed-Size: $installed_kb
Depends: nodejs
Description: Vite+ (vp) unified web toolchain, native bionic build for Termux.
 Dev server, build, test, lint, format and package management in one
 CLI. Zero glibc dependencies; requires Android API >= $ANDROID_API
 (Android 9+). Built from voidzero-dev/vite-plus $VITE_PLUS_VERSION
 by vite-plus-termux. Project-local vite-plus: install the
 vite-plus-$VITE_PLUS_VERSION.tgz release asset with npm, or alias
 @jamesandrs/vite-plus-termux@latest from npm.
EOF2
deb="$DIST_DIR/${PKG_NAME}_${VITE_PLUS_VERSION}_aarch64.deb"
dpkg-deb --build --root-owner-group "$deb_root" "$deb" >/dev/null
dpkg-deb --info "$deb" >/dev/null || die "built .deb failed dpkg-deb --info: $deb"
dpkg-deb --contents "$deb" >/dev/null || die "built .deb failed dpkg-deb --contents: $deb"
log "deb: $deb"

# --- termux-pacman package ---
pacman_pkg="$DIST_DIR/${PKG_NAME}-$VITE_PLUS_VERSION-aarch64.pkg.tar.xz"
"$ROOT_DIR/scripts/build-pacman-pkg.sh" "$bin" "$pacman_pkg"

# --- npm tarball with android binding injected ---
"$ROOT_DIR/scripts/make-npm-tarball.sh"
tgz="$DIST_DIR/vite-plus-$VITE_PLUS_VERSION.tgz"
[[ -f "$tgz" ]] || die "npm tarball missing: $tgz"
scoped_tgz="$DIST_DIR/jamesandrs-vite-plus-termux-$VITE_PLUS_VERSION.tgz"
[[ -f "$scoped_tgz" ]] || die "scoped npm tarball missing: $scoped_tgz"

(cd "$DIST_DIR" && sha256sum "$(basename "$deb")" "$(basename "$pacman_pkg")" "$(basename "$tgz")" "$(basename "$scoped_tgz")" > SHA256SUMS)
log "checksums: $DIST_DIR/SHA256SUMS"
cat "$DIST_DIR/SHA256SUMS"
