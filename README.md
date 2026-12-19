# vite-plus-termux

[![Build](https://github.com/jamesandrs/vite-plus-termux/actions/workflows/build.yml/badge.svg)](https://github.com/jamesandrs/vite-plus-termux/actions/workflows/build.yml)
[![Latest release](https://img.shields.io/github/v/release/jamesandrs/vite-plus-termux)](https://github.com/jamesandrs/vite-plus-termux/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Vite+](https://viteplus.dev) (`vp` — dev server, build, test, lint,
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
it fetches pinned vite-plus/rolldown/oxc-node/vite-task trees,
applies a small Termux transform series, and cross-compiles for
`aarch64-linux-android` with the Android NDK.

## Status

**Pipeline-ready, not yet device-validated.** The cross-build is
verified locally (`vp` bionic PIE, binding `.node` aarch64 ELF, zero
glibc `DT_NEEDED`); on-device validation on Termux is pending the
first release. See `docs/porting-notes.md` for the honest list —
notably fspy file-access tracking is stubbed (vite-task caching sees
no accesses) and `vp`'s Node/package-manager management is untested
on Termux paths.

Requirements:

- Android arm64 (aarch64), Android API >= 28 (Android 9+)
- Termux (F-Droid / GitHub builds), `$PREFIX=/data/data/com.termux/files/usr`
- `nodejs` (package dependency; `vp` delegates to the project-local
  vite-plus, which runs on Node)

## Install

One command — auto-detects apt/pkg vs termux-pacman, registers the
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
pkg upgrade vite-plus        # apt/pkg
pacman -Syu vite-plus        # termux-pacman
```

### Project-local vite-plus

Global `vp` delegates to the project-local `vite-plus` package, so a
project also needs the android binding in `node_modules`. Each
release ships the upstream npm tarball with
`binding/vite-plus.android-arm64.node` injected (plus the
`@rolldown/binding-android-arm64` optional dependency upstream
omits):

```bash
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@1.11.1-termux.1
# or the GitHub release tarball (same contents, name vite-plus):
npm install -D https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/vite-plus-1.11.1-termux.tgz
vp dev
```

The tarball version must match the global `vp` version — the binding
loader enforces version equality. Pin both to the same release.

The installer refuses to run outside Termux/aarch64. For apt/pkg it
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

Needs Rust (pinned channel), Android NDK r27c, Node/npm, cmake, make:

```bash
export ANDROID_NDK_HOME=/path/to/android-ndk-r27c
make build     # fetch + patch + cross-compile + verify
make package   # .deb + pacman pkg + npm tarball + SHA256SUMS in dist/
make test      # shell unit tests
```

## How it works

See `docs/architecture.md` (build graph, why four pinned trees) and
`docs/porting-notes.md` (blocker matrix, device checklist).
`patches/README.md` documents every transform.

## License

MIT. Vite+ itself is MIT-licensed by VoidZero Inc.; binaries built
by this project contain Vite+, Rolldown, Oxc and vite-task code.
