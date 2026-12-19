#!/usr/bin/env bash
set -euo pipefail
# build-pacman-pkg.sh <vp-binary> <outfile.pkg.tar.xz>
# Payload: usr/bin/vp plus vpr/vpx symlinks (argv0 dispatch, as
# upstream's global install creates them).
#
# Build a termux-pacman package manually (no makepkg on the CI runner).
# Layout follows the termux-pacman official absolute form (see
# opencode-termux packing/pacman/PKGBUILD.native): payload members are
# `data/data/com.termux/files/usr/...` with NO leading slash, RootDir
# falls back to /.
#
# The invalid-archive / disk-limit failures seen in other Termux pacman
# packages come from malformed archives or a wrong `size` in .PKGINFO;
# here size is the exact payload byte count and the finished archive is
# validated (xz -t, member listing, size field) before it can ship.
source "$(dirname "$0")/lib/common.sh"

bin="${1:-}"
out="${2:-}"
[[ -n "$bin" && -n "$out" ]] || die "usage: build-pacman-pkg.sh <binary> <outfile.pkg.tar.xz>"
[[ -f "$bin" ]] || die "binary not found: $bin"
require_cmd tar
require_cmd xz

payload_rel="data/data/com.termux/files/usr/bin/vp"
size_bytes="$(stat -c%s "$bin" 2>/dev/null || stat -f%z "$bin")"
builddate="${SOURCE_DATE_EPOCH:-$(date +%s)}"

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/$(dirname "$payload_rel")"
install -m755 "$bin" "$stage/$payload_rel"
ln -s vp "$stage/$(dirname "$payload_rel")/vpr"
ln -s vp "$stage/$(dirname "$payload_rel")/vpx"
cat >"$stage/.PKGINFO" <<EOF
pkgname = $PKG_NAME
pkgbase = $PKG_NAME
pkgver = $VITE_PLUS_VERSION-$PKGREL
pkgdesc = Vite+ (vp) unified web toolchain, native bionic build for Termux (Android API >= $ANDROID_API)
url = https://github.com/jamesandrs/vite-plus-termux
builddate = $builddate
packager = $MAINTAINER
size = $size_bytes
arch = aarch64
license = MIT
depend = nodejs
optdepend = git: version control integration
EOF

cat >"$stage/.BUILDINFO" <<EOF
format = 2
pkgname = $PKG_NAME
pkgbase = $PKG_NAME
pkgver = $VITE_PLUS_VERSION-$PKGREL
pkgarch = aarch64
packager = $MAINTAINER
builddate = $builddate
EOF

# .MTREE (gzipped), matching official termux-pacman packages: libalpm uses
# it for file integrity checks; a missing/wrong mtree is one of the ways a
# hand-rolled package ends up rejected as an invalid archive.
require_cmd gzip
{
  echo "#mtree"
  echo "/set type=file uid=0 gid=0 mode=644"
  for f in .BUILDINFO .PKGINFO; do
    echo "./$f time=$builddate.0 size=$(stat -c%s "$stage/$f") md5digest=$(md5sum "$stage/$f" | cut -d' ' -f1) sha256digest=$(sha256sum "$stage/$f" | cut -d' ' -f1)"
  done
  d=""
  IFS='/' read -ra parts <<<"$(dirname "$payload_rel")"
  for p in "${parts[@]}"; do
    d="${d:+$d/}$p"
    echo "./$d time=$builddate.0 mode=755 type=dir"
  done
  echo "./$payload_rel time=$builddate.0 mode=755 size=$size_bytes md5digest=$(md5sum "$stage/$payload_rel" | cut -d' ' -f1) sha256digest=$(sha256sum "$stage/$payload_rel" | cut -d' ' -f1)"
  echo "./$(dirname "$payload_rel")/vpr time=$builddate.0 mode=777 type=link link=vp"
  echo "./$(dirname "$payload_rel")/vpx time=$builddate.0 mode=777 type=link link=vp"
} | gzip -n >"$stage/.MTREE"

chmod 644 "$stage/.BUILDINFO" "$stage/.MTREE" "$stage/.PKGINFO"
find "$stage/data" -type d -exec chmod 755 {} +
mkdir -p "$(dirname "$out")"
# Deterministic-ish: sorted members, root ownership, fixed mtime. Include
# the data/ tree recursively so directory entries exist, exactly like
# official termux-pacman packages (verified against termux-exec from
# service.termux-pacman.dev, 2026-12-18).
tar --sort=name --owner=0 --group=0 --numeric-owner \
  --mtime="@$builddate" -cJf "$out" -C "$stage" .BUILDINFO .MTREE .PKGINFO data

# --- validation gate: a broken archive must never ship ---
xz -t "$out" || die "pacman package failed xz -t: $out"
listing="$(tar -tJf "$out")"
for m in .PKGINFO .BUILDINFO .MTREE data/ data/data/com.termux/files/usr/bin/; do
  grep -qx "$m" <<<"$listing" || die "pacman package missing member $m: $out"
done
# Capture first: early-exit grep in a pipefail pipeline SIGPIPEs tar.
mtree="$(tar -xJOf "$out" .MTREE | gzip -dc)"
grep -q "sha256digest=$(sha256sum "$bin" | cut -d' ' -f1)" <<<"$mtree" \
  || die ".MTREE payload sha256 mismatch: $out"
grep -qx "$payload_rel" <<<"$listing" \
  || die "pacman package missing payload $payload_rel: $out"
pkginfo="$(tar -xJOf "$out" .PKGINFO)"
grep -qx "size = $size_bytes" <<<"$pkginfo" \
  || die ".PKGINFO size mismatch (want exactly $size_bytes payload bytes): $out"
grep -qx 'arch = aarch64' <<<"$pkginfo" || die ".PKGINFO arch is not aarch64: $out"
grep -qx "pkgver = $VITE_PLUS_VERSION-$PKGREL" <<<"$pkginfo" \
  || die ".PKGINFO pkgver mismatch: $out"
log "pacman pkg: $out (payload $size_bytes bytes)"
