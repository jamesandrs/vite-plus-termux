# Changelog

All notable vite-plus-termux releases. Versions mirror upstream
[vite-plus](https://github.com/voidzero-dev/vite-plus) exactly
(earlier releases used a `-termux.<n>` packaging suffix).

## Unreleased

- Rebased transforms onto upstream vite-plus 1.12.0: vite-task
  renamed `vt_materialized_artifact` to `fspy_artifact`, so the
  bionic errno patch moved with it; the android cfg sed is now
  idempotent on re-runs (already-widened anchors skipped, the fspy
  linux/android split left to its patch). Secondary inputs
  (rolldown/oxc-node/vite-task/Rust, vite-plus-core alignment) are
  derived from the 1.12.0 upstream tree/tarball as before; the
  rolldown binding version now derives from vite-plus-core's
  `bundledVersions.rolldown` (the tarball optionalDependencies
  derivation never matched upstream's manifest and would have
  failed packaging). Not device-verified yet.

- Version naming mirrors upstream exactly: tag `v<ver>`, npm
  `@jamesandrs/vite-plus-termux@<ver>`, plain tarball/asset names —
  no `-termux.<n>` suffix. `PKGREL` remains only as the internal
  apt/pacman packaging revision (3 for the plain 1.11.1 release, so
  it upgrades the `1.11.1-2` packages). Guides install the local
  half with `@latest` instead of a pinned version.
- npm distribution: `@jamesandrs/vite-plus-termux` published to npm
  (first publish manual by the maintainer; trusted publishing via
  OIDC configured for CI, published with `--tag latest`). Projects
  alias it as
  `"vite-plus": "npm:@jamesandrs/vite-plus-termux@latest"`.
- CI/release workflow overhaul: plan → build → publish jobs (only the
  publish job holds a write token; the build job that runs upstream
  code is read-only), actions pinned to commit SHAs with Dependabot
  updates, categorized release notes (Added/Fixed/Changed/… from
  commit subjects, upstream update, install commands, asset table),
  tag↔pins consistency check, and idempotent release publishing.
  A failed build no longer opens an issue — the log tail lands in the
  run summary and `build.log` is uploaded as an artifact.
- Installer hosted on GitHub Pages
  (https://jamesandrs.github.io/vite-plus-termux/install.sh, landing
  page + install.sh only, deployed by pages.yml on installer
  changes). The package repository itself stays on GitHub Releases
  (`releases/latest/download`, unlimited download bandwidth).
  NDK r27c → r30 (current LTS), Node pinned to the LTS line
  (`lts/*`, Node 26) in CI.

## 1.11.1-termux.2 — 2026-12-19

- Packaging revision 2: validates npm trusted publishing from CI
  (first OIDC publish of `@jamesandrs/vite-plus-termux`); installer
  uses `apt` (not `pkg`) throughout.

## 1.11.1-termux.1 — 2026-12-19

Initial release.

- Native bionic build of Vite+ 1.11.1: `vp`/`vpr`/`vpx`
  cross-compiled for `aarch64-linux-android` (NDK, API 28+), zero
  glibc dependencies, plus the `vite-plus.android-arm64.node` napi
  binding upstream never publishes.
- Transform series: android cfg widening (vite-plus + vite-task),
  bionic errno fix, fspy stubbed on android (commands untracked),
  vite-task `[patch]` to the patched sibling checkout,
  `vt_client_napi` built for android and fed via prebuilt dir.
- Packaging: Termux `.deb` (`vite-plus`, aarch64, apt) +
  `vite-plus-<ver>-1-aarch64.pkg.tar.xz` (termux-pacman) +
  `vite-plus-<ver>-termux.tgz` (upstream npm tarball with android
  binding injected and `@rolldown/binding-android-arm64` optional
  dependency) + `SHA256SUMS`. Runtime dep: `nodejs`.
- One-command installer auto-detecting apt vs termux-pacman,
  registering the matching flat repo served as GitHub Release
  assets via `releases/latest/download`, direct-download fallback.
- Daily scheduled workflow: auto-release when upstream vite-plus
  publishes a newer version (sub-pin drift fails loud, publishes
  nothing); apt+pacman repo indices ship as release assets.
