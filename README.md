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

**Released, device validation pending.** Versions mirror upstream
Vite+ exactly — release `v<x.y.z>` and npm
`@jamesandrs/vite-plus-termux@<x.y.z>` are upstream `<x.y.z>` with
Termux packaging, no suffix. Built and verified in CI (`vp` bionic
PIE, binding `.node` aarch64 ELF, zero glibc `DT_NEEDED`).
On-device validation (`vp --version`, a real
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

Vite+ on Termux has two halves and both are required — they do not
conflict, and neither substitutes for the other:

1. **Global `vp`** (Termux package) — the entry point. Inside a
   project it delegates to the project-local copy. Upstream's own
   installer and `npm i -g vite-plus` only ship glibc/musl builds, so
   on Termux the global half must come from here.
2. **Project-local `vite-plus`** (npm) — what `vite.config.ts`
   imports and what global `vp` delegates to, with the
   `vite-plus.android-arm64.node` binding injected.

Versions must match in lockstep: global `vp`, local package, and
binding are the same upstream version (the loader enforces it when
`NAPI_RS_ENFORCE_VERSION_CHECK` is set, and delegation assumes it).
When upgrading one half, upgrade the other.

### Installation script (recommended, global `vp`)

One command — auto-detects apt vs termux-pacman, registers the
vite-plus-termux repository (flat repos served as GitHub Release
assets via `releases/latest/download`, both formats; installer
hosted on [GitHub Pages](https://jamesandrs.github.io/vite-plus-termux))
and installs `vite-plus` (binaries: `vp`, `vpr`, `vpx`):

```bash
curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh
vp --version
```

### npm (project-local `vite-plus`)

Run inside each Vite+ project. Plain `npm install` resolves
`vite-plus` from the registry — upstream's binding-less build —
regardless of the global install, so the local entry must point at
this project's build (which also adds the
`@rolldown/binding-android-arm64` optional dependency upstream omits):

```bash
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest
```

Then run the project as usual:

```bash
vp dev
```

### npm — update `vite-plus-core`

Existing projects (e.g. the Laravel starter) pin the core in two
places, matched to their bundled `vite-plus` version:

```json
"dependencies": { "vite": "npm:@voidzero-dev/vite-plus-core@<old-core>" },
"overrides": { "vite": "npm:@voidzero-dev/vite-plus-core@<old-core>" }
```

Updating `vite-plus` alone leaves those pins behind, and `vp` refuses
to run (`Expected @voidzero-dev/vite-plus-core@<new-core>, but found
@voidzero-dev/vite-plus-core@<old-core>`). Replace both pins with the
core version the latest Termux build depends on — read from the
package itself, so it stays in lockstep even if a newer core is
published before the matching Termux build:

```bash
CORE=$(npm view @jamesandrs/vite-plus-termux@latest dependencies.vite)
npm pkg set "dependencies.vite=$CORE" "overrides.vite=$CORE"
```

Set both pins before installing: updating only one makes npm abort
with `EOVERRIDE` (override conflicts with direct dependency). Then
install the project-local Termux build:

```bash
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest
```

Verify `vite` and `vite-plus` resolved to the matched pair:

```bash
npm ls vite vite-plus
vp toolchain
```

If a stale `node_modules` still reports the old core, reinstall
clean:

```bash
rm -rf node_modules package-lock.json
npm install
```

### Manual install — apt (.deb, global `vp`)

Download `vite-plus_<version>_aarch64.deb` from the
[latest release](https://github.com/jamesandrs/vite-plus-termux/releases/latest),
then:

```bash
apt install ./vite-plus_<version>_aarch64.deb
```

### Manual install — termux-pacman (global `vp`)

Download `vite-plus-<version>-aarch64.pkg.tar.xz` from the
[latest release](https://github.com/jamesandrs/vite-plus-termux/releases/latest),
then:

```bash
pacman -U ./vite-plus-<version>-aarch64.pkg.tar.xz
```

Verify manual downloads against the release `SHA256SUMS`.

### Direct download (no repository registered)

The installer downloads the package file from the release, verifies
its SHA-256 against `SHA256SUMS`, and installs it directly — no
apt/pacman repository is registered, so upgrades are manual:

```bash
curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh -s -- --direct
```

### Upgrade — apt (global `vp`)

```bash
apt update && apt install --only-upgrade vite-plus
```

### Upgrade — termux-pacman (global `vp`)

```bash
pacman -Syu vite-plus
```

### Upgrade — npm (project-local `vite-plus`)

```bash
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest
```

If the project pins `vite`/`overrides` to a `vite-plus-core` version,
also run [npm — update `vite-plus-core`](#npm--update-vite-plus-core)
so the core moves with it.

### What the installer registers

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
Force a mode with `--apt` / `--pacman`.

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

### Uninstall — apt (global `vp`)

```bash
apt remove vite-plus
rm -f $PREFIX/etc/apt/sources.list.d/vite-plus-termux.list
```

### Uninstall — termux-pacman (global `vp`)

```bash
pacman -R vite-plus
```

Then remove the `[vite-plus-termux]` section from
`$PREFIX/etc/pacman.conf`.

### Uninstall — npm (project-local `vite-plus`)

Run inside each project:

```bash
npm uninstall vite-plus
```

## Troubleshooting

- **`Cannot find module './vite-plus.android-arm64.node'`** — the
  project-local `vite-plus` is upstream's registry build. Reinstall
  it via the npm alias or tarball above, then remove stale state:
  `rm -rf node_modules package-lock.json && npm install`. A plain
  `npm install` with `"vite-plus": "<version>"` in `package.json`
  will keep fetching the binding-less upstream package.
- **Version mismatch / binding refuses to load** — global `vp` and
  local package versions differ. Align both to the same upstream
  version (global via apt/pacman, local via `@latest` above).
- **`vite` / `@voidzero-dev/vite-plus-core` errors after swapping
  local vite-plus** — starters pin the core in `dependencies.vite`
  and `overrides.vite`, matched to their bundled vite-plus version.
  Replace both pins with the core the latest Termux build expects:
  see [npm — update `vite-plus-core`](#npm--update-vite-plus-core).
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
