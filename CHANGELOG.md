# Changelog

All notable vite-plus-termux releases. Versions track upstream
vite-plus; `-termux.<n>` is the packaging revision.

## Unreleased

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

## 1.11.1-termux.1 — unreleased

Initial release preparation.

- Native bionic build of Vite+ 1.11.1: `vp`/`vpr`/`vpx`
  cross-compiled for `aarch64-linux-android` (NDK, API 28+), zero
  glibc dependencies, plus the `vite-plus.android-arm64.node` napi
  binding upstream never publishes.
- Transform series: android cfg widening (vite-plus + vite-task),
  bionic errno fix, fspy stubbed on android (commands untracked),
  vite-task `[patch]` to the patched sibling checkout,
  `vt_client_napi` built for android and fed via prebuilt dir.
- Packaging: Termux `.deb` (`vite-plus`, aarch64, apt/pkg) +
  `vite-plus-<ver>-1-aarch64.pkg.tar.xz` (termux-pacman) +
  `vite-plus-<ver>-termux.tgz` (upstream npm tarball with android
  binding injected and `@rolldown/binding-android-arm64` optional
  dependency) + `SHA256SUMS`. Runtime dep: `nodejs`.
- One-command installer auto-detecting apt/pkg vs termux-pacman,
  registering the matching flat repo served as GitHub Release
  assets via `releases/latest/download`, direct-download fallback.
- Daily scheduled workflow: auto-release when upstream vite-plus
  publishes a newer version (sub-pin drift fails loud, publishes
  nothing); apt+pacman repo indices ship as release assets.
