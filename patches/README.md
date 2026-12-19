# Patch series

Applied to the pinned trees (`scripts/lib/pins.sh`) by
`scripts/apply-patches.sh`, which fails loud on anchor drift.
Upstream [Vite+](https://github.com/voidzero-dev/vite-plus) ships no `android-arm64` build: the `vp` binary and
the napi binding exist for Linux/macOS/Windows (glibc/musl) only, so
on Termux `vp dev` dies with `Cannot find module
'./vite-plus.android-arm64.node'`. The binding loader already has an
android-arm64 branch — this overlay supplies the missing binaries.

## Mechanical sed transforms (in apply-patches.sh, not .patch files)

Too many files for a reviewable patch; each is a single anchored
substitution, verified against the pinned trees:

| Transform | Where | Why |
|---|---|---|
| `target_os = "linux"` → `any(target_os = "linux", target_os = "android")` | vite-plus `crates/**/*.rs`, `packages/cli/binding/src`, workspace `Cargo.toml`; vite-task `crates/**/*.rs` + `Cargo.toml`s | Android is a Linux kernel with bionic libc. Upstream cfg gates (platform detection, unix helpers, fs/io) never list `android`, so compilation fails before any real porting issue. Nested `any()` inside an existing `any()` is valid cfg. |
| Strip `, artifact = "bin"\|"cdylib"` (+ its `target =`) | vite-task `Cargo.toml`, `crates/fspy_elf_loader_tests/Cargo.toml`, `crates/vt_bin/Cargo.toml` | Artifact dependencies need nightly `-Z bindeps`; stable cargo refuses to even parse the workspace. The crates using them are benchmarks/tests we never build. Stripping lets stable Rust build `vt_client_napi`. |

## Real patches

| Patch | Tree | What | Why |
|---|---|---|---|
| `vite-plus/0001-cargo-patch-vite-task.patch` | [vite-plus](https://github.com/voidzero-dev/vite-plus) | `[patch."https://github.com/voidzero-dev/vite-task.git"]` pointing 11 crates at `../vite-task-patched/crates/*` | vite-task is a git dependency; the android fixes below must apply to it, so the build uses the patched sibling checkout `fetch-upstream.sh` clones. |
| `vite-task/0001-bionic-errno.patch` | [vite-task](https://github.com/voidzero-dev/vite-task) | `errno_ptr()` helper: `libc::__errno()` on android, `__errno_location()` elsewhere, in `vt_materialized_artifact` | bionic has no glibc `__errno_location`. |
| `vite-task/0002-fspy-android-stub.patch` | [vite-task](https://github.com/voidzero-dev/vite-task) | New `crates/fspy/src/android/mod.rs`: stub `SpyImpl` (untracked spawn via `into_tokio_command`, `is_traced_by_outer_fspy() = false`); `lib.rs` cfg split linux/android | fspy's Linux implementation is a seccomp/SIGSYS preload launcher; Android apps cannot trap children that way and there is no android preload artifact. Commands run untracked; vite-task caching simply sees no file accesses (cache misses, never wrong hits). |
