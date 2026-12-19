#!/data/data/com.termux/files/usr/bin/sh
# install.sh — install vite-plus-termux into Termux.
#
#   curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh
#
# Auto-detects the package manager: termux-pacman if pacman is set up,
# otherwise apt. Either way exactly one repository is registered:
# flat repos served as GitHub Release assets via releases/latest/download
# (same layout as omp-termux; GitHub Pages hosts only this installer),
# so upgrades are just
# `apt install --only-upgrade vite-plus` or `pacman -Syu vite-plus`.
#
#   --apt      force apt mode
#   --pacman   force termux-pacman mode
#   --direct   fallback: download the .deb / .pkg.tar.xz from the GitHub
#              release, verify SHA-256, install the file directly
#
# Env: VITE_PLUS_TERMUX_VERSION=<x.y.z>      pin a version
#      VITE_PLUS_TERMUX_REPO=<url>           override the repo base URL
#      VITE_PLUS_TERMUX_INSTALL_MODE=auto|apt|pacman|direct
set -eu

REPO="jamesandrs/vite-plus-termux"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
SITE="${VITE_PLUS_TERMUX_REPO:-https://github.com/jamesandrs/vite-plus-termux/releases/latest/download}"
MODE="${VITE_PLUS_TERMUX_INSTALL_MODE:-auto}"
case "${1:-}" in
  --apt) MODE="apt" ;;
  --pacman) MODE="pacman" ;;
  --direct) MODE="direct" ;;
  "") ;;
  *) printf 'Error: unknown argument: %s (want --apt, --pacman or --direct)\n' "$1" >&2; exit 1 ;;
esac

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Termux-only: refuse anywhere else instead of dropping a bionic binary
# onto a glibc system (or vice versa).
case "$(uname -s)" in
  Linux) ;;
  *) die "vite-plus-termux only supports Termux on Android (uname -s: $(uname -s))" ;;
esac
case "$(uname -m)" in
  aarch64|arm64) ;;
  *) die "vite-plus-termux is arm64-only (uname -m: $(uname -m))" ;;
esac
[ -d "$PREFIX/bin" ] || die "Termux prefix not found: $PREFIX (is this Termux?)"

# termux-pacman is set up when pacman exists and its config is present.
have_pacman() {
  command -v pacman >/dev/null 2>&1 && [ -f "$PREFIX/etc/pacman.conf" ]
}
if [ "$MODE" = "auto" ]; then
  if have_pacman; then MODE="pacman"; else MODE="apt"; fi
fi

install_apt() {
  command -v apt >/dev/null 2>&1 || die "apt not found — is this Termux?"
  sources_dir="$PREFIX/etc/apt/sources.list.d"
  mkdir -p "$sources_dir"
  # trusted=yes: the repo is unsigned (no GPG key to manage on-device).
  # Integrity still comes from HTTPS transport plus the per-package
  # MD5/SHA256 hashes in the Packages index, which apt verifies.
  printf 'deb [trusted=yes arch=aarch64] %s/ ./\n' "$SITE" \
    > "$sources_dir/vite-plus-termux.list"
  printf '==> apt source: %s\n' "$sources_dir/vite-plus-termux.list"
  apt update
  if [ -n "${VITE_PLUS_TERMUX_VERSION:-}" ]; then
    apt install -y "vite-plus=$VITE_PLUS_TERMUX_VERSION*"
  else
    apt install -y vite-plus
  fi
  printf 'Upgrade later with: apt update && apt install --only-upgrade vite-plus\n'
}

install_pacman() {
  have_pacman || die "termux-pacman not set up (no pacman / $PREFIX/etc/pacman.conf)"
  conf="$PREFIX/etc/pacman.conf"
  if grep -q '^\[vite-plus-termux\]' "$conf"; then
    printf '==> pacman repo already registered in %s\n' "$conf"
  else
    # SigLevel TrustAll: unsigned repo (see apt trusted=yes rationale);
    # integrity from HTTPS + SHA256 in the sync db desc entries.
    {
      printf '\n[vite-plus-termux]\n'
      printf 'SigLevel = Optional TrustAll\n'
      printf 'Server = %s\n' "$SITE"
    } >> "$conf"
    printf '==> pacman repo registered in %s\n' "$conf"
  fi
  if [ -n "${VITE_PLUS_TERMUX_VERSION:-}" ]; then
    pacman -Sy --noconfirm "vite-plus>=$VITE_PLUS_TERMUX_VERSION"
  else
    pacman -Sy --noconfirm vite-plus
  fi
  printf 'Upgrade later with: pacman -Syu vite-plus\n'
}

install_direct() {
  command -v curl >/dev/null 2>&1 || die "curl is required: apt install curl"
  version="${VITE_PLUS_TERMUX_VERSION:-}"
  if [ -n "$version" ]; then
    tag="v$version"
  else
    latest_url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
      "https://github.com/$REPO/releases/latest")" \
      || die "could not resolve latest $REPO release (none published yet?)"
    tag="${latest_url##*/}"
    version="${tag#v}"
    [ -n "$version" ] && [ "$version" != "$tag" ] \
      || die "unexpected release tag: $tag"
  fi
  # Public versions mirror upstream (tag v<x.y.z>, plain asset
  # names). Pre-rename releases (v<x.y.z>-termux.<n>) carried the
  # packaging revision in the pacman asset name and, when > 1, the
  # .deb filename; keep resolving those while one is still latest.
  case "$version" in
    *-termux.*)
      pkgrel="${version##*-termux.}"
      version="${version%-termux.*}"
      if have_pacman; then
        asset="vite-plus-${version}-${pkgrel}-aarch64.pkg.tar.xz"
      elif [ "$pkgrel" != "1" ]; then
        asset="vite-plus_${version}-${pkgrel}_aarch64.deb"
      else
        asset="vite-plus_${version}_aarch64.deb"
      fi
      ;;
    *)
      if have_pacman; then
        asset="vite-plus-${version}-aarch64.pkg.tar.xz"
      else
        asset="vite-plus_${version}_aarch64.deb"
      fi
      ;;
  esac
  base="https://github.com/$REPO/releases/download/$tag"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  printf '==> downloading %s %s\n' "$REPO" "$version"
  curl -fsSL "$base/$asset" -o "$tmp/$asset" \
    || die "download failed: $base/$asset"
  curl -fsSL "$base/SHA256SUMS" -o "$tmp/SHA256SUMS" \
    || die "download failed: $base/SHA256SUMS"
  expected="$(grep " $asset\$" "$tmp/SHA256SUMS" | cut -d' ' -f1 || true)"
  [ -n "$expected" ] || die "$asset not listed in SHA256SUMS"
  actual="$(sha256sum "$tmp/$asset" | cut -d' ' -f1)"
  [ "$actual" = "$expected" ] || die "SHA-256 mismatch for $asset (want $expected, got $actual)"
  if have_pacman; then
    pacman -U --noconfirm "$tmp/$asset"
  else
    apt install -y "$tmp/$asset"
  fi
  printf '==> installed from %s\n' "$asset"
}

case "$MODE" in
  apt) install_apt ;;
  pacman) install_pacman ;;
  direct) install_direct ;;
  *) die "unknown install mode: $MODE (want auto, apt, pacman or direct)" ;;
esac

"$PREFIX/bin/vp" --version \
  || die "installed vp failed to run - please report with tools/probe-device.sh output"
printf 'Project-local vite-plus (with the android binding, version-matched):\n'
printf '  npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest\n'
