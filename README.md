# vite-plus-termux

[![Build](https://github.com/jamesandrs/vite-plus-termux/actions/workflows/build.yml/badge.svg)](https://github.com/jamesandrs/vite-plus-termux/actions/workflows/build.yml)
[![Latest release](https://img.shields.io/github/v/release/jamesandrs/vite-plus-termux)](https://github.com/jamesandrs/vite-plus-termux/releases/latest)
[![npm](https://img.shields.io/npm/v/@jamesandrs/vite-plus-termux)](https://www.npmjs.com/package/@jamesandrs/vite-plus-termux)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Vite+](https://github.com/voidzero-dev/vite-plus) ([viteplus.dev](https://viteplus.dev), `vp` — dev server, build, test, lint,
format, package management in one CLI) for **Termux on Android
arm64** — a native bionic build, modeled on
[omp-termux](https://github.com/jamesandrs/omp-termux) and
[laravel-cli-termux](https://github.com/jamesandrs/laravel-cli-termux).

Upstream ships prebuilt binaries for Linux/macOS/Windows only. On
Termux, a project using Vite+ dies immediately:

```
Error: Cannot find module './vite-plus.android-arm64.node'
```

The binding loader already knows the `android-arm64` filename —
upstream just never builds it. This repo is a patch + build overlay:
it fetches pinned [vite-plus](https://github.com/voidzero-dev/vite-plus)/[rolldown](https://github.com/rolldown/rolldown)/[oxc-node](https://github.com/oxc-project/oxc-node)/[vite-task](https://github.com/voidzero-dev/vite-task) trees,
applies a small Termux transform series, and cross-compiles for
`aarch64-linux-android` with the Android NDK.

## Status

**Released, device validation pending.** `v1.11.1-termux.1` is live
(GitHub Release + npm `@jamesandrs/vite-plus-termux`), built and
verified in CI (`vp` bionic PIE, binding `.node` aarch64 ELF, zero
glibc `DT_NEEDED`). On-device validation (`vp --version`, a real
project's `vp dev`/`vp build`) has not been reported yet — see
`docs/porting-notes.md` for the honest list. Notably fspy
file-access tracking is stubbed (vite-task caching sees no accesses)
and `vp`'s Node/package-manager management is untested on Termux
paths. Daily upstream check (00:00 UTC) auto-releases new Vite+
versions; no CI cache storage is used and CI failures never open
issues.

Requirements:

- Android arm64 (aarch64), Android API >= 28 (Android 9+)
- Termux (F-Droid / GitHub builds), `$PREFIX=/data/data/com.termux/files/usr`
- `nodejs` (package dependency; `vp` delegates to the project-local
  vite-plus, which runs on Node)

## Install

One command — auto-detects apt vs termux-pacman, registers the
vite-plus-termux repository (flat repos served as GitHub Release
assets via `releases/latest/download`, both formats; installer
hosted on [GitHub Pages](https://jamesandrs.github.io/vite-plus-termux))
and installs
`vite-plus` (binaries: `vp`, `vpr`, `vpx`):

```bash
curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh
vp --version
```

Upgrade later with:

```bash
apt update && apt install --only-upgrade vite-plus   # apt
pacman -Syu vite-plus                                  # termux-pacman
```

### Project-local vite-plus (global vs local)

There are two halves and both are required — they do not conflict,
and neither substitutes for the other:

- **Global `vp`** (this Termux package): the entry point. Inside a
  project it delegates to the project-local copy. Upstream's own
  installer and `npm i -g vite-plus` only ship glibc/musl builds, so
  on Termux the global half must come from here.
- **Project-local `vite-plus`** (npm): what `vite.config.ts` imports
  and what global `vp` delegates to. Plain `npm install` resolves
  `vite-plus` from the registry — upstream's binding-less build —
  regardless of the global install. The local entry must point at
  this project's build, which injects
  `binding/vite-plus.android-arm64.node` (plus the
  `@rolldown/binding-android-arm64` optional dependency upstream
  omits):

```bash
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@1.11.1-termux.2
# or the GitHub release tarball (same contents, name vite-plus):
npm install -D https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/vite-plus-1.11.1-termux.tgz
vp dev
```

Versions must match in lockstep: global `vp`, local package, and
binding are the same upstream version (the loader enforces it when
`NAPI_RS_ENFORCE_VERSION_CHECK` is set, and delegation assumes it).
When upgrading one half, upgrade the other.

The installer refuses to run outside Termux/aarch64. For apt it
writes exactly one source file,
`$PREFIX/etc/apt/sources.list.d/vite-plus-termux.list`:

```text
deb [trusted=yes arch=aarch64] https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/ ./
```

For termux-pacman it appends one repo section to
`$PREFIX/etc/pacman.conf`:

```ini
[vite-plus-termux]
SigLevel = Optional TrustAll
Server = https://github.com/jamesandrs/vite-plus-termux/releases/latest/download
```

Repos are unsigned (`trusted=yes` / `SigLevel = Optional TrustAll`);
integrity comes from HTTPS plus the hashes in the repo indices.
`install.sh --direct` downloads the package file from the release,
verifies SHA-256 against `SHA256SUMS`, and installs it directly.

## Build from source

Needs Rust via rustup at the `RUST_VERSION` pin in
`scripts/lib/pins.sh` with the `aarch64-linux-android` target,
Android NDK r30 LTS, Node LTS/npm, cmake, make, `dpkg-deb`/`xz`.
Full guide: `CONTRIBUTING.md`.

```bash
make test      # shell unit tests (no upstream trees needed)
export ANDROID_NDK_HOME=/path/to/android-ndk-r30
make build     # fetch + patch + cross-compile + verify
make package   # .deb + pacman pkg + npm tarballs + SHA256SUMS in dist/
```

## Uninstall

```bash
apt remove vite-plus                 # apt
pacman -R vite-plus                  # termux-pacman
rm -f $PREFIX/etc/apt/sources.list.d/vite-plus-termux.list   # apt repo
# termux-pacman: remove the [vite-plus-termux] section from $PREFIX/etc/pacman.conf
npm uninstall vite-plus              # per project (local half)
```

## Troubleshooting

- **`Cannot find module './vite-plus.android-arm64.node'`** — the
  project-local `vite-plus` is upstream's registry build. Reinstall
  it via the npm alias or tarball above, then remove stale state:
  `rm -rf node_modules package-lock.json && npm install`. A plain
  `npm install` with `"vite-plus": "<version>"` in `package.json`
  will keep fetching the binding-less upstream package.
- **Version mismatch / binding refuses to load** — global `vp` and
  local package versions differ. Align both to the same
  `<version>-termux.<n>` release.
- **`vite` / `@voidzero-dev/vite-plus-core` errors after swapping
  local vite-plus** — starters pin a core override
  (`"vite": "npm:@voidzero-dev/vite-plus-core@<core>"` plus
  `overrides`) matched to their bundled vite-plus version. When you
  move local vite-plus to a newer release, bump the core override to
  the version that release expects (`vp toolchain` shows the
  toolchain versions) and reinstall from a clean `node_modules`.
- **`vp env` / `vp install` / `vp upgrade` misbehave** — Node and
  package-manager management is untested on Termux and may fetch
  glibc builds. Use Termux `nodejs` and upgrade via apt/pacman.

## How it works

See `docs/architecture.md` (build graph, why four pinned trees) and
`docs/porting-notes.md` (blocker matrix, device checklist).
`patches/README.md` documents every transform.

## License

MIT. [Vite+](https://github.com/voidzero-dev/vite-plus) itself is MIT-licensed by VoidZero Inc.; binaries built
by this project contain [Vite+](https://github.com/voidzero-dev/vite-plus), [Rolldown](https://github.com/rolldown/rolldown), [Oxc](https://github.com/oxc-project/oxc) and [vite-task](https://github.com/voidzero-dev/vite-task) code.
