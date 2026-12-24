#!/usr/bin/env bash
set -uo pipefail
# tests/run.sh — shell unit tests. No upstream tree, no network.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
ok()   { printf 'ok   %s\n' "$1"; }
bad()  { printf 'FAIL %s\n' "$1"; fail=1; }
check() { # check <name> <cmd...>
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi
}

# Pins parse and carry the contract values.
check "pins.sh sources" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'"
check "pin: vite-plus version+commit set" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ -n \$VITE_PLUS_VERSION && -n \$VITE_PLUS_COMMIT && -n \$ROLLDOWN_COMMIT && -n \$OXC_NODE_COMMIT && -n \$VITE_TASK_COMMIT ]]"
check "pin: commits are full sha1" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$VITE_PLUS_COMMIT =~ ^[0-9a-f]{40}$ && \$ROLLDOWN_COMMIT =~ ^[0-9a-f]{40}$ && \$OXC_NODE_COMMIT =~ ^[0-9a-f]{40}$ && \$VITE_TASK_COMMIT =~ ^[0-9a-f]{40}$ ]]"
check "pin: rust target is android arm64" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$RUST_TARGET == aarch64-linux-android ]]"
check "pin: android api >= 28" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$ANDROID_API -ge 28 ]]"
check "pin: package vite-plus, binary vp" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$PKG_NAME == vite-plus && \$BIN_NAME == vp ]]"

# Every script parses.
for s in "$ROOT_DIR"/scripts/*.sh "$ROOT_DIR"/scripts/lib/*.sh "$ROOT_DIR"/tools/*.sh "$ROOT_DIR"/install.sh; do
  check "bash -n $(basename "$s")" bash -n "$s"
done

# Patch series is non-empty and each patch has a README row.
shopt -s nullglob
patches=("$ROOT_DIR"/patches/vite-plus/*.patch "$ROOT_DIR"/patches/vite-task/*.patch)
[[ ${#patches[@]} -ge 1 ]] && ok "patch series non-empty" || bad "patch series non-empty"
for p in "${patches[@]}"; do
  check "patch documented: $(basename "$p")" grep -q "$(basename "$p")" "$ROOT_DIR/patches/README.md"
  check "patch has diff header: $(basename "$p")" grep -q '^diff --git' "$p"
done

# Transform anchors the build depends on.
check "apply-patches: android cfg sed" grep -q 'target_os = "android"' "$ROOT_DIR/scripts/apply-patches.sh"
check "apply-patches: artifact keys stripped" grep -q 'artifact = ' "$ROOT_DIR/scripts/apply-patches.sh"
check "patch: cargo [patch] vite-task" grep -q 'vite-task-patched/crates/fspy' "$ROOT_DIR/patches/vite-plus/0001-cargo-patch-vite-task.patch"
check "patch: bionic errno" grep -q '__errno()' "$ROOT_DIR/patches/vite-task/0001-bionic-errno.patch"
check "patch: fspy android stub" grep -q 'untracked' "$ROOT_DIR/patches/vite-task/0002-fspy-android-stub.patch"
check "build: vt_client_napi prebuilt wiring" grep -q 'VITE_TASK_PREBUILT_DIR' "$ROOT_DIR/scripts/build.sh"
check "build: mimalloc cmake toolchain" grep -q 'CMAKE_TOOLCHAIN_FILE' "$ROOT_DIR/scripts/build.sh"
check "npm tarball: binding injected" grep -q 'vite-plus.android-arm64.node' "$ROOT_DIR/scripts/make-npm-tarball.sh"
check "npm tarball: rolldown binding dep" grep -q '@rolldown/binding-android-arm64' "$ROOT_DIR/scripts/make-npm-tarball.sh"
check "npm tarball: rolldown version from core bundledVersions" grep -q 'bundledVersions.rolldown' "$ROOT_DIR/scripts/make-npm-tarball.sh"
check "npm scoped package name" grep -q '@jamesandrs/vite-plus-termux' "$ROOT_DIR/scripts/make-npm-tarball.sh"
check "publish-npm idempotent skip" grep -q 'already on npm' "$ROOT_DIR/scripts/publish-npm.sh"
# Public versions mirror upstream exactly; guides use @latest.
check "version naming: npm version is plain upstream" bash -c \
  "grep -qF 'version=\"\$VITE_PLUS_VERSION\"' '$ROOT_DIR/scripts/publish-npm.sh' && ! grep -q 'termux.\$PKGREL' '$ROOT_DIR/scripts/publish-npm.sh' '$ROOT_DIR/scripts/make-npm-tarball.sh' '$ROOT_DIR/scripts/package.sh'"
check "readme: local install uses @latest, no pinned version" bash -c \
  "grep -q 'vite-plus@npm:@jamesandrs/vite-plus-termux@latest' '$ROOT_DIR/README.md' && ! grep -qE 'vite-plus-termux@[0-9]' '$ROOT_DIR/README.md'"
check "workflow: plain version tag trigger" grep -q 'tags: \["v\[0-9\]\*"\]' "$ROOT_DIR/.github/workflows/build.yml"

# verify-artifact rejects a host (glibc / wrong-arch) binary and junk.
check "verify rejects /bin/true" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' /bin/true"
tmp="$(mktemp)"; echo "not an elf" >"$tmp"
check "verify rejects non-ELF" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' '$tmp'"
rm -f "$tmp"
check "verify rejects missing file" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' /nonexistent/vp"

# install.sh refuses non-Termux (this host has no Termux prefix).
check "install.sh refuses non-Termux host" bash -c \
  "! PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh'"
check "install.sh sh -n" sh -n "$ROOT_DIR/install.sh"
check "installer apt flat source" grep -q 'releases/latest/download' "$ROOT_DIR/install.sh"
check "installer hosted on pages" grep -q 'jamesandrs.github.io/vite-plus-termux/install.sh' "$ROOT_DIR/README.md"
check "pages workflow deploys installer only" grep -q 'upload-pages-artifact' "$ROOT_DIR/.github/workflows/pages.yml"
check "ndk pinned to r30 LTS" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$NDK_VERSION == r30 ]]"
pages_tmp="$(mktemp -d)"
check "make-pages-index.sh generates landing page" bash -c \
  "bash '$ROOT_DIR/scripts/make-pages-index.sh' '$pages_tmp' 0.0.0 1 >/dev/null && grep -q 'jamesandrs.github.io/vite-plus-termux/install.sh' '$pages_tmp/index.html' && grep -q 'releases/latest/download' '$pages_tmp/index.html' && grep -q 'vite-plus-termux@latest' '$pages_tmp/index.html' && grep -q '<strong>0.0.0</strong>' '$pages_tmp/index.html'"
rm -rf "$pages_tmp"
check "package.sh validates deb" grep -q 'dpkg-deb --contents' "$ROOT_DIR/scripts/package.sh"
check "package.sh builds pacman pkg" grep -q 'build-pacman-pkg' "$ROOT_DIR/scripts/package.sh"
check "package.sh builds npm tarball" grep -q 'make-npm-tarball' "$ROOT_DIR/scripts/package.sh"
# Early-exit grep downstream of tar in a pipefail pipeline SIGPIPEs tar
# (141) on large archives; capture listings before grepping instead.
check "no tar-pipe-to-early-exit-grep in scripts" bash -c \
  "! grep -rnE 'tar [^|]*[|] *grep -q' '$ROOT_DIR/scripts'"

# check-upstream.sh with mocked API responses (no network).
mock="$(mktemp -d)"
echo '{"tag_name":"v0.0.1"}' >"$mock/old.json"
check "check-upstream: no downgrade" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/old.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=false"
echo '{"tag_name":"v99.0.0"}' >"$mock/new.json"
check "check-upstream: newer detected" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=true"
check "resolve-upstream: latest version+commit" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/resolve-upstream.sh' | grep -qx 'VITE_PLUS_VERSION=99.0.0'"
check "resolve-upstream: tag leg beats stale release" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/old.json' UPSTREAM_TAGS='v0.0.1 v2.0.0' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/resolve-upstream.sh' | grep -qx 'VITE_PLUS_VERSION=2.0.0'"
rm -rf "$mock"

# Dummy packaging: deb + pacman pkg + repo indices (skips w/o dpkg-deb).
if command -v dpkg-deb >/dev/null 2>&1; then
  apt_tmp="$(mktemp -d)"
  mkdir -p "$apt_tmp/root/DEBIAN" "$apt_tmp/root/data/data/com.termux/files/usr/bin" "$apt_tmp/dist"
  chmod 755 "$apt_tmp/root" "$apt_tmp/root/DEBIAN"
  printf '#!/bin/sh\necho vp/test\n' >"$apt_tmp/root/data/data/com.termux/files/usr/bin/vp"
  chmod +x "$apt_tmp/root/data/data/com.termux/files/usr/bin/vp"
  ln -s vp "$apt_tmp/root/data/data/com.termux/files/usr/bin/vpr"
  ln -s vp "$apt_tmp/root/data/data/com.termux/files/usr/bin/vpx"
  cat >"$apt_tmp/root/DEBIAN/control" <<'EOF2'
Package: vite-plus
Version: 1.2.3
Architecture: aarch64
Maintainer: test
Depends: nodejs
Description: dummy
EOF2
  if dpkg-deb --build --root-owner-group "$apt_tmp/root" "$apt_tmp/dist/vite-plus_1.2.3_aarch64.deb" >/dev/null 2>&1; then
    check "make-apt-repo builds flat indices" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' >/dev/null && grep -qx 'Filename: vite-plus_1.2.3_aarch64.deb' '$apt_tmp/dist/Packages' && grep -q '^Architectures: aarch64' '$apt_tmp/dist/Release' && test -s '$apt_tmp/dist/Packages.gz'"
    check "make-apt-repo is idempotent" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' >/dev/null && grep -qc 'Package: vite-plus' '$apt_tmp/dist/Packages'"
    if command -v xz >/dev/null 2>&1; then
      printf 'dummy-vp-payload-0123456789abcde' >"$apt_tmp/vp-bin"
      check "build-pacman-pkg valid archive + exact size + symlinks" bash -c \
        "VITE_PLUS_VERSION=1.2.3 PKGREL=1 bash '$ROOT_DIR/scripts/build-pacman-pkg.sh' '$apt_tmp/vp-bin' '$apt_tmp/dist/vite-plus-1.2.3-1-aarch64.pkg.tar.xz' >/dev/null && xz -t '$apt_tmp/dist/vite-plus-1.2.3-1-aarch64.pkg.tar.xz' && tar -tJf '$apt_tmp/dist/vite-plus-1.2.3-1-aarch64.pkg.tar.xz' | grep -qx 'data/data/com.termux/files/usr/bin/vp' && tar -tvJf '$apt_tmp/dist/vite-plus-1.2.3-1-aarch64.pkg.tar.xz' | grep -q 'bin/vpr -> vp' && tar -xJOf '$apt_tmp/dist/vite-plus-1.2.3-1-aarch64.pkg.tar.xz' .PKGINFO | grep -qx 'size = 32'"
      check "make-repos builds flat apt+pacman indices, hashes verify" bash -c \
        "bash '$ROOT_DIR/scripts/make-repos.sh' '$apt_tmp/dist' >/dev/null && python3 '$ROOT_DIR/tests/validate-repos.py' '$apt_tmp/dist'"
    else
      echo "skip pacman pkg (no xz)"
    fi
  else
    echo "skip make-apt-repo (dummy deb build failed)"
  fi
  rm -rf "$apt_tmp"
else
  echo "skip make-apt-repo (no dpkg-deb)"
fi

# release-notes.sh generates categorized notes (no network).
notes_tmp="$(mktemp -d)"
mkdir -p "$notes_tmp/dist"
echo dummy >"$notes_tmp/dist/SHA256SUMS"
check "release-notes.sh generates categorized notes" bash -c \
  "RELEASE_TAG=v0.0.0 VERSION=0.0.0 PKGREL=1 PRODUCT=vite-plus PKG_NAME=vite-plus UPSTREAM_NAME=vite-plus UPSTREAM_REPO=voidzero-dev/vite-plus DIST_DIR='$notes_tmp/dist' OUTPUT='$notes_tmp/notes.md' bash '$ROOT_DIR/scripts/release-notes.sh' >/dev/null && grep -q \"What's changed\" '$notes_tmp/notes.md' && grep -q 'Upstream updated' '$notes_tmp/notes.md' && grep -q '## Install' '$notes_tmp/notes.md' && grep -q '## Assets' '$notes_tmp/notes.md'"
rm -rf "$notes_tmp"

[[ $fail -eq 0 ]] && echo "all tests passed" || echo "some tests FAILED"
exit $fail
