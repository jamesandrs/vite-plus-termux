# Contributing / development guide

This repo is a Termux-only overlay for
[Vite+](https://github.com/voidzero-dev/vite-plus) (`vp`): it fetches
four pinned upstream trees (vite-plus, rolldown, oxc-node, vite-task),
applies the transforms in `scripts/apply-patches.sh` + `patches/`,
cross-compiles the global `vp` binary and the
`vite-plus.android-arm64.node` binding for bionic, and ships both
halves: Termux `.deb` + `.pkg.tar.xz` for the global CLI, and the
project-local package as release tarballs +
`@jamesandrs/vite-plus-termux` on npm. There is no Vite+ source in this
repo — upstream trees live under `build/` after `make fetch` and are
never committed.

Read `docs/architecture.md` (build graph, why four trees) and
`docs/porting-notes.md` before changing the build.

## Prerequisites (Linux x86_64 host)

- **Rust via rustup**, the exact channel in `scripts/lib/pins.sh`
  (`RUST_VERSION`), with the `aarch64-linux-android` target installed:
  `rustup toolchain install <RUST_VERSION> --target aarch64-linux-android`
  `scripts/build.sh` pins `RUSTUP_TOOLCHAIN` to it — vite-task's own
  `rust-toolchain.toml` asks for nightly, which lacks the android
  target here; do not remove the override.
- **Android NDK** at the `NDK_VERSION` in `scripts/lib/pins.sh`
  (r30 LTS), with `ANDROID_NDK_HOME` pointing at it.
- **Node LTS + npm** (npm tarball assembly/publish), **cmake** and a C
  compiler host toolchain (mimalloc builds via cmake against the NDK
  toolchain file), `git`, `make`, `dpkg-deb`, `xz`.

## Development loop

```bash
make test      # shell unit tests; no upstream trees, no network — run first
export ANDROID_NDK_HOME=/path/to/android-ndk-r30
make fetch     # clone pinned vite-plus/rolldown/oxc-node/vite-task into build/
make patch     # apply sed transforms + patches/ (fail loud on drift)
make build     # fetch + patch + cross-compile vp + binding + verify ELF
make package   # .deb + .pkg.tar.xz + npm tarballs + SHA256SUMS under dist/
make clean     # remove build/ and dist/
```

Outputs: `vp` and the `.node` binding in
`build/artifacts/<VITE_PLUS_VERSION>/`, packages/tarballs in `dist/`.
`build/` and `dist/` are generated; never commit them.

For a Rust-only change, the fast gate is a cross-check inside the
fetched tree (there is no `Cargo.toml` at this repo's root, so running
cargo here does nothing):

```bash
make patch
cd build/vite-plus
cargo check --target aarch64-linux-android
```

That needs the NDK/cmake environment `scripts/build.sh` sets up
(linker, `CMAKE_TOOLCHAIN_FILE`, `RUSTUP_TOOLCHAIN`); if it fails on
environment rather than code, `make build` is the authoritative gate.

## Ground rules

- **One target**: Android arm64 (bionic, API >= 28). No glibc/musl/proot
  variants, no x86_64 Termux builds. Distribution is `.deb` +
  `.pkg.tar.xz` + npm tarball release assets +
  `@jamesandrs/vite-plus-termux` on npm; flat repos are served as
  GitHub Release assets via `releases/latest/download` (GitHub Pages
  hosts only the installer landing page + `install.sh`, deployed by
  `pages.yml`). Installer and docs use `apt`, not `pkg`.
- **Fail loud, never silent-skip**: a transform anchor that does not
  match, an invalid archive, or a glibc DT_NEEDED aborts the build.
- **Test locally before pushing**: Actions minutes are the maintainer's
  budget. Verify on a local cross toolchain before committing; CI
  confirms, it does not debug. Build triggers are manual dispatch,
  release tags (`v*`, mirroring upstream), and the daily 00:00 UTC upstream
  check — commits never build. No `actions/cache` storage; CI
  failures never open issues (log tail in the run summary +
  `build.log` artifact).
- **Honest status**: do not claim a subsystem works on Termux until
  observed on a device. Update `docs/porting-notes.md`.
- **Purely latest upstream, no manual pins**: builds and the daily
  check resolve the latest upstream release at run time
  (`scripts/resolve-upstream.sh`: max of releases/latest and the
  highest semver tag; secondary inputs derived from the upstream
  tree). `scripts/lib/pins.sh` (vite-plus version/commit, rolldown/oxc-node/vite-task
  sub-pins, Rust, NDK, API) is only the generated record /
  offline fallback the workflow commits back — never hand-bump it.
  A new upstream version still means rebasing `patches/` if anchors
  drift (build fails loud) and re-running device gates.
- **Version lockstep**: global `vp`, the npm package, and the binding
  ship the same upstream version, always — the loader enforces it.
  Public versions mirror upstream exactly: tag
  `v<VITE_PLUS_VERSION>`, npm `@jamesandrs/vite-plus-termux@<VITE_PLUS_VERSION>`
  (published `--tag latest` via trusted publishing, OIDC, no token;
  `scripts/publish-npm.sh`). `PKGREL` is only the internal
  apt/pacman packaging revision. Guides use `@latest`, never a
  pinned version.

## Patches and transforms

- Transforms are minimal and anchored to the pinned trees. Prefer cfg
  widening (`target_os = "linux"` → `any(linux, android)`) or stubbing
  a Linux-only mechanism over adding Termux-specific features. fspy
  stays stubbed on android — do not attempt the seccomp preload.
- Mechanical sed transforms live in `scripts/apply-patches.sh`; real
  patches are numbered per tree (`patches/vite-plus/NNNN-*.patch`,
  `patches/vite-task/NNNN-*.patch`). Document every transform in
  `patches/README.md` (what + why) — `tests/run.sh` fails on an
  undocumented patch.
- Verify the full series applies cleanly to pristine pinned trees
  (`make clean && make patch`) and `make test` passes before opening
  a PR.

## Releases

Tag `v<VITE_PLUS_VERSION>` (or let the daily upstream check do it).
The workflow builds, packages, generates the apt/pacman repo
indices, publishes the GitHub release (indices + packages + tarballs
together), then publishes the scoped tarball to npm via trusted
publishing. Manual dispatch builds an artifact only, unless
`publish_release` is checked. Packaging respin of the same upstream
version: bump `PKGREL`, force-move the tag, re-run — release assets
clobber and apt/pacman upgrade via `PKGREL`, but npm cannot
republish the same version, so the npm tarball only changes with a
new upstream version.

## Bug reports

Use the bug report template and attach `tools/probe-device.sh`
output. Device model, Android version, and Termux version matter.
