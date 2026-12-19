#!/usr/bin/env bash
set -euo pipefail
# make-apt-repo.sh <dist-dir> [output-dir]
#
# Generate a FLAT apt repository index (Packages, Packages.gz, Release)
# for the .deb in <dist-dir>, written into <output-dir> (default:
# <dist-dir> itself). Index files only — no package copying.
#
# Why flat + release assets: same layout as omp-termux — indices ship
# as GitHub Release assets next to the .deb (no gh-pages branch to
# maintain), and clients point at the always-newest release:
#
#   deb [trusted=yes arch=aarch64] \
#     https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/ ./
#
# apt fetches ./Release and ./Packages.gz from that base, and the
# stanza Filename is the bare .deb basename, resolved against the same
# base — i.e. the .deb asset of the same (latest) release. Upgrades
# work because latest/download always serves the newest release's
# indices and packages together.
#
# The repo is unsigned; clients use `trusted=yes` (see install.sh).
# Integrity comes from HTTPS transport plus the per-package MD5/SHA256
# hashes in the Packages index, which apt verifies on download.
source "$(dirname "$0")/lib/common.sh"

dist_dir="${1:-}"
out_dir="${2:-$dist_dir}"
# Absolutize: subshells cd elsewhere and must still find the output dir
# (CI passes a relative "dist"; a relative out_dir broke tar -czf there).
dist_dir="$(realpath -m "$dist_dir")"
out_dir="$(realpath -m "$out_dir")"
[[ -n "$dist_dir" ]] || die "usage: make-apt-repo.sh <dist-dir> [output-dir]"
[[ -d "$dist_dir" ]] || die "dist dir not found: $dist_dir"
require_cmd dpkg-deb
require_cmd gzip
mkdir -p "$out_dir"

shopt -s nullglob
debs=("$dist_dir"/*.deb)
[[ ${#debs[@]} -ge 1 ]] || die "no .deb files in $dist_dir"
IFS=$'\n' debs=($(printf '%s\n' "${debs[@]}" | sort -V))
unset IFS

packages="$out_dir/Packages"
: >"$packages"
for deb in "${debs[@]}"; do
  # Fail loud on a broken archive: never publish an invalid .deb.
  dpkg-deb --info "$deb" >/dev/null || die "invalid .deb (dpkg-deb --info failed): $deb"
  dpkg-deb --contents "$deb" >/dev/null || die "invalid .deb (dpkg-deb --contents failed): $deb"
  arch="$(dpkg-deb -f "$deb" Architecture)"
  [[ "$arch" == "aarch64" ]] || die "wrong architecture in $deb: $arch (want aarch64)"
  for field in Package Version Architecture Maintainer Section Priority \
               Installed-Size Depends Recommends Description; do
    value="$(dpkg-deb -f "$deb" "$field" 2>/dev/null || true)"
    [[ -n "$value" ]] || continue
    # Multi-line fields (Description) keep their continuation lines.
    printf '%s: %s\n' "$field" "$value" >>"$packages"
  done
  # Flat repo: bare basename, resolved against the source base URL.
  printf 'Filename: %s\n' "$(basename "$deb")" >>"$packages"
  printf 'Size: %s\n' "$(stat -c%s "$deb")" >>"$packages"
  printf 'MD5sum: %s\n' "$(md5sum "$deb" | cut -d' ' -f1)" >>"$packages"
  printf 'SHA256: %s\n' "$(sha256_of "$deb")" >>"$packages"
  printf '\n' >>"$packages"
  log "apt index: $(basename "$deb")"
done
gzip -9 -n -c "$packages" >"$packages.gz"

{
  echo "Origin: vite-plus-termux"
  echo "Label: vite-plus-termux"
  echo "Suite: stable"
  echo "Codename: stable"
  echo "Date: $(date -u '+%a, %d %b %Y %H:%M:%S UTC')"
  echo "Architectures: aarch64"
  echo "Components: main"
  echo "Description: Vite+ (vp) native bionic build for Termux (Android arm64)"
  echo "MD5Sum:"
  for f in Packages Packages.gz; do
    printf ' %s %s %s\n' "$(md5sum "$out_dir/$f" | cut -d' ' -f1)" \
      "$(stat -c%s "$out_dir/$f")" "$f"
  done
  echo "SHA256:"
  for f in Packages Packages.gz; do
    printf ' %s %s %s\n' "$(sha256_of "$out_dir/$f")" \
      "$(stat -c%s "$out_dir/$f")" "$f"
  done
} >"$out_dir/Release"

log "apt flat repo indices ready: $out_dir (${#debs[@]} package(s))"
