# Changelog

All notable vite-plus-termux releases. Versions track upstream
vite-plus; `-termux.<n>` is the packaging revision.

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
