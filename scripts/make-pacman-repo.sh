#!/usr/bin/env bash
set -euo pipefail
# make-pacman-repo.sh <dist-dir> [output-dir]
#
# Generate the termux-pacman sync databases for the .pkg.tar.xz in
# <dist-dir>, written into <output-dir> (default: <dist-dir> itself):
#
#   vite-plus-termux.db.tar.gz  sync db (desc entries)
#   vite-plus-termux.db           copy (pacman tries both names)
#   vite-plus-termux.files.tar.gz / .files
#
# Index files only — no package copying. The databases ship as GitHub
# Release assets next to the package (same layout as omp-termux, no
# gh-pages hosting), and clients use the
# always-newest release as the server (install.sh writes this into
# $PREFIX/etc/pacman.conf):
#
#   [vite-plus-termux]
#   SigLevel = Optional TrustAll
#   Server = https://github.com/jamesandrs/vite-plus-termux/releases/latest/download
#
# pacman fetches $Server/vite-plus-termux.db and the desc %FILENAME% is the
# bare package basename, resolved against the same base — the package
# asset of the same (latest) release.
#
# Unsigned repo: SigLevel TrustAll, integrity from HTTPS plus the
# SHA256 in each desc entry, which pacman verifies on download.
source "$(dirname "$0")/lib/common.sh"

dist_dir="${1:-}"
out_dir="${2:-$dist_dir}"
# Absolutize: subshells cd elsewhere and must still find the output dir
# (CI passes a relative "dist"; a relative out_dir broke tar -czf there).
dist_dir="$(realpath -m "$dist_dir")"
out_dir="$(realpath -m "$out_dir")"
[[ -n "$dist_dir" ]] || die "usage: make-pacman-repo.sh <dist-dir> [output-dir]"
[[ -d "$dist_dir" ]] || die "dist dir not found: $dist_dir"
require_cmd tar
require_cmd xz
mkdir -p "$out_dir"

shopt -s nullglob
pkgs=("$dist_dir"/*.pkg.tar.xz)
[[ ${#pkgs[@]} -ge 1 ]] || die "no .pkg.tar.xz files in $dist_dir"
IFS=$'\n' pkgs=($(printf '%s\n' "${pkgs[@]}" | sort -V))
unset IFS

# Field from .PKGINFO: pkginfo_field <pkginfo-text> <key>
pkginfo_field() {
  sed -n "s/^$2 = //p" <<<"$1" | head -n1
}

db_stage="$(mktemp -d)"
trap 'rm -rf "$db_stage"' EXIT
mkdir -p "$db_stage/db" "$db_stage/files"
for pkg in "${pkgs[@]}"; do
  xz -t "$pkg" || die "invalid pacman package (xz -t failed): $pkg"
  # Capture first: early-exit grep in a pipefail pipeline SIGPIPEs tar.
  listing="$(tar -tJf "$pkg")"
  grep -qx '.PKGINFO' <<<"$listing" \
    || die "invalid pacman package (no .PKGINFO): $pkg"
  pkginfo="$(tar -xJOf "$pkg" .PKGINFO)" \
    || die "cannot read .PKGINFO from $pkg"
  name="$(pkginfo_field "$pkginfo" pkgname)"
  ver="$(pkginfo_field "$pkginfo" pkgver)"
  desc="$(pkginfo_field "$pkginfo" pkgdesc)"
  arch="$(pkginfo_field "$pkginfo" arch)"
  isize="$(pkginfo_field "$pkginfo" size)"
  url="$(pkginfo_field "$pkginfo" url)"
  license="$(pkginfo_field "$pkginfo" license)"
  builddate="$(pkginfo_field "$pkginfo" builddate)"
  packager="$(pkginfo_field "$pkginfo" packager)"
  [[ -n "$name" && -n "$ver" && -n "$isize" ]] \
    || die "incomplete .PKGINFO in $pkg"
  [[ "$arch" == "aarch64" ]] || die "wrong arch in $pkg: $arch (want aarch64)"
  entry="$db_stage/db/$name-$ver"
  mkdir -p "$entry"
  {
    printf '%%FILENAME%%\n%s\n\n' "$(basename "$pkg")"
    printf '%%NAME%%\n%s\n\n' "$name"
    printf '%%BASE%%\n%s\n\n' "$name"
    printf '%%VERSION%%\n%s\n\n' "$ver"
    printf '%%DESC%%\n%s\n\n' "$desc"
    printf '%%GROUPS%%\n\n'
    printf '%%CSIZE%%\n%s\n\n' "$(stat -c%s "$pkg")"
    printf '%%ISIZE%%\n%s\n\n' "$isize"
    printf '%%SHA256SUM%%\n%s\n\n' "$(sha256_of "$pkg")"
    printf '%%URL%%\n%s\n\n' "$url"
    printf '%%LICENSE%%\n%s\n\n' "$license"
    printf '%%ARCH%%\n%s\n\n' "$arch"
    printf '%%BUILDDATE%%\n%s\n\n' "$builddate"
    printf '%%PACKAGER%%\n%s\n\n' "$packager"
    depends="$(sed -n 's/^depend = //p' <<<"$pkginfo")"
    if [[ -n "$depends" ]]; then
      printf '%%DEPENDS%%\n%s\n\n' "$depends"
    fi
    optdepends="$(sed -n 's/^optdepend = //p' <<<"$pkginfo")"
    if [[ -n "$optdepends" ]]; then
      printf '%%OPTDEPENDS%%\n%s\n\n' "$optdepends"
    fi
  } >"$entry/desc"
  fentry="$db_stage/files/$name-$ver"
  mkdir -p "$fentry"
  cp "$entry/desc" "$fentry/desc"
  {
    printf '%%FILES%%\n'
    tar -tJf "$pkg" | grep -v '^\.' | sort
    printf '\n'
  } >"$fentry/files"
  log "pacman index: $(basename "$pkg")"
done

(cd "$db_stage/db" && tar --sort=name --owner=0 --group=0 --numeric-owner \
  -czf "$out_dir/vite-plus-termux.db.tar.gz" vite-plus-*)
cp -f "$out_dir/vite-plus-termux.db.tar.gz" "$out_dir/vite-plus-termux.db"
(cd "$db_stage/files" && tar --sort=name --owner=0 --group=0 --numeric-owner \
  -czf "$out_dir/vite-plus-termux.files.tar.gz" vite-plus-*)
cp -f "$out_dir/vite-plus-termux.files.tar.gz" "$out_dir/vite-plus-termux.files"
log "pacman repo indices ready: $out_dir (${#pkgs[@]} package(s))"
