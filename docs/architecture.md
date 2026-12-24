# Architecture

vite-plus-termux is a patch + build overlay on [vite-plus](https://github.com/voidzero-dev/vite-plus), not a fork: no upstream
source is vendored. The build fetches four pinned trees
(`scripts/lib/pins.sh`), applies the Termux transforms
(`patches/README.md`), cross-compiles, verifies, and packages.

## Why four trees

| Tree | Pin source | Role |
|---|---|---|
| `build/vite-plus` ([vite-plus](https://github.com/voidzero-dev/vite-plus)) | latest upstream release tag (purely-latest resolve; `v1.12.0` at last patch rebase) | `vp_global_cli` (the `vp` binary) + `vite-plus-cli` napi binding |
| `build/vite-plus/rolldown` ([rolldown](https://github.com/rolldown/rolldown)) | upstream `packages/tools/.upstream-versions.json` | path dependency of the binding (`rolldown` feature) |
| `build/vite-plus/oxc-node` ([oxc-node](https://github.com/oxc-project/oxc-node)) | same | path dependency of the binding (`oxc-node` feature) |
| `build/vite-task-patched` ([vite-task](https://github.com/voidzero-dev/vite-task)) | upstream `Cargo.lock` git rev (prebuilt-* tag) | `fspy`/`vt*` git dependencies, patched for android via `[patch]` |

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
   once artifact-dep keys are stripped (verified in CI).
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
   tarballs with the binding injected (`make-npm-tarball.sh`: plain
   `vite-plus-<ver>.tgz` release asset + scoped
   `jamesandrs-vite-plus-termux-<ver>.tgz` for npm; public versions
   mirror upstream exactly, `PKGREL` is internal apt/pacman
   revision only),
   `SHA256SUMS`. All archives validated before shipping.
6. **Distribute** like [omp-termux](https://github.com/jamesandrs/omp-termux): flat apt + pacman repo indices
   (`make-repos.sh`) ship as GitHub Release assets next to the
   packages; clients point at `releases/latest/download`. Unsigned
   repos; integrity from HTTPS + index hashes. GitHub Pages hosts
   only the installer landing page + `install.sh` (pages.yml).

## Two halves, both required

- **Global `vp`** (the Termux package): entry point, delegates to
  the project-local vite-plus.
- **Project-local `vite-plus`** (npm `@jamesandrs/vite-plus-termux`,
  aliased as `vite-plus`, or the tarball asset): upstream tarball +
  injected `binding/vite-plus.android-arm64.node` +
  `@rolldown/binding-android-arm64` optional dependency. The loader
  already had the android-arm64 branch; versions must match exactly.
  npm cannot know about the global install — a plain registry
  `vite-plus` dependency always fetches upstream's binding-less
  build, so the alias/tarball entry in `package.json` is mandatory.

## Release automation

`.github/workflows/build.yml`:

- `workflow_dispatch` — manual build, artifact only (optional
  release publish input).
- Tag `v<version>` — build + publish GitHub release + npm publish
  via trusted publishing (OIDC, `--tag latest`; first-ever publish
  was manual, and the publish step skips gracefully until the
  package exists, or when that version is already on npm).
- Daily schedule (00:00 UTC) — `scripts/check-upstream.sh` compares our
  latest release against the latest upstream vite-plus (max of
  releases/latest and highest semver tag, `scripts/resolve-upstream.sh`);
  newer upstream builds that resolved version, releases `v<ver>`, and
  commits the resolved record. Secondary inputs (rolldown/oxc-node/
  vite-task commits, Rust channel, rolldown JS version) are derived
  from the upstream tree/tarball at the tag — no hand-derived sub-pins.
  Dispatch builds latest too; a tag build resolves the tag's version.
  Unchanged upstream exits before building.

Commits never trigger builds (Actions budget). No `actions/cache`
storage anywhere — builds compile cold (cargo caches ate gigabytes).
CI failures never open issues: log tail in the run summary plus a
`build.log` artifact. NDK r30 LTS, Node `lts/*`.
