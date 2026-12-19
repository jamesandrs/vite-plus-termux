# Architecture

vite-plus-termux is a patch + build overlay, not a fork: no upstream
source is vendored. The build fetches four pinned trees
(`scripts/lib/pins.sh`), applies the Termux transforms
(`patches/README.md`), cross-compiles, verifies, and packages.

## Why four trees

| Tree | Pin source | Role |
|---|---|---|
| `build/vite-plus` | release tag `v1.11.1` | `vp_global_cli` (the `vp` binary) + `vite-plus-cli` napi binding |
| `build/vite-plus/rolldown` | upstream `packages/tools/.upstream-versions.json` | path dependency of the binding (`rolldown` feature) |
| `build/vite-plus/oxc-node` | same | path dependency of the binding (`oxc-node` feature) |
| `build/vite-task-patched` | upstream `Cargo.lock` git rev (prebuilt-* tag) | `fspy`/`vt*` git dependencies, patched for android via `[patch]` |

The `vite` checkout upstream's `sync-remote` also fetches is not
needed for the cargo build. Note the build is not `--locked`: the
`[patch]` section changes the lockfile by design.

## Build steps (`scripts/build.sh`)

1. **Fetch + transform** (`fetch-upstream.sh`, `apply-patches.sh`):
   mechanical `target_os` sed, artifact-dep key stripping, three
   real patches. Fail loud on anchor drift.
2. **`vt_client_napi` first**: upstream embeds a prebuilt Node addon
   per target (`crates/vt/prebuilt.txt`); none exists for android.
   We build the cdylib for `aarch64-linux-android`, drop it in
   `build/vt-prebuilt/` as `vt-client-napi-aarch64-linux-android.node`,
   append its sha256 line to `prebuilt.txt`, and set
   `VITE_TASK_PREBUILT_DIR` for the main build. Stable Rust suffices
   once artifact-dep keys are stripped (verified locally).
3. **Main build**: `cargo build --release -p vp_global_cli
   -p vite-plus-cli --features vite-plus-cli/rolldown,vite-plus-cli/oxc-node
   --target aarch64-linux-android`, NDK clang as linker.
   mimalloc (inside the rolldown binding) builds via cmake and needs
   `CMAKE_TOOLCHAIN_FILE=$NDK/build/cmake/android.toolchain.cmake`,
   `ANDROID_ABI=arm64-v8a`, `ANDROID_PLATFORM=android-28`.
4. **Verify** (`verify-artifact.sh`): aarch64 ELF, bionic interpreter
   for `vp`, zero glibc `DT_NEEDED` for both artifacts.
5. **Package** (`package.sh`): `.deb` + `.pkg.tar.xz` (payload
   `usr/bin/vp` + `vpr`/`vpx` symlinks, runtime dep `nodejs`), npm
   tarball with the binding injected (`make-npm-tarball.sh`),
   `SHA256SUMS`. All archives validated before shipping.
6. **Distribute** like omp-termux: flat apt + pacman repo indices
   (`make-repos.sh`) ship as GitHub Release assets next to the
   packages; clients point at `releases/latest/download`. Unsigned
   repos; integrity from HTTPS + index hashes. No gh-pages.

## Two halves, both required

- **Global `vp`** (the Termux package): entry point, delegates to
  the project-local vite-plus.
- **Project-local `vite-plus`** (the npm tarball asset): upstream
  tarball + injected `binding/vite-plus.android-arm64.node` +
  `@rolldown/binding-android-arm64` optional dependency. The loader
  already had the android-arm64 branch; versions must match exactly.

## Release automation

`.github/workflows/build.yml`:

- `workflow_dispatch` — manual build, artifact only.
- Tag `v<version>-termux.<n>` — build + publish release.
- Daily schedule — `scripts/check-upstream.sh` compares the pin
  against the latest vite-plus release; newer upstream bumps
  `VITE_PLUS_VERSION`/`VITE_PLUS_COMMIT`, builds, releases
  `v<ver>-termux.1`, commits the bump. Sub-checkout pins
  (rolldown/oxc-node/vite-task) and `ROLLDOWN_VERSION` are NOT
  auto-bumped — if upstream moved them, the build fails loud and
  fails the run instead of publishing (no issue opened); a human rebases
  the pins.
  Unchanged upstream exits before building.

Commits never trigger builds (Actions budget). Cargo registry +
target dirs are cached with a restore/save split (save always);
`fetch-upstream.sh` parks restored `target/` dirs aside before
cloning fresh at the pinned commits.
