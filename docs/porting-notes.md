# Porting notes

Honest status: **released (`v1.11.1-termux.1` live, `.2` in flight),
not yet device-validated.** CI builds verify the artifacts (`vp`
bionic PIE ~15 MB, binding aarch64 ELF, zero glibc `DT_NEEDED`) and
`@jamesandrs/vite-plus-termux@1.11.1-termux.1` is published on npm;
nothing below marked "untested" has been observed on a phone yet.

## Blocker matrix

| Area | State | Notes |
|---|---|---|
| `vp` binary compile (android) | ✅ CI | cfg sed only; bionic PIE |
| napi binding compile ([rolldown](https://github.com/rolldown/rolldown)+[oxc-node](https://github.com/oxc-project/oxc-node)) | ✅ CI | mimalloc needs wrapper cmake toolchain (ANDROID_ABI as cmake var, not env) |
| `vt_client_napi` addon | ✅ CI | built for android, fed via `VITE_TASK_PREBUILT_DIR`; stable Rust after artifact-key strip |
| bionic errno | ✅ patched | `__errno()` vs `__errno_location()` |
| fspy file-access tracking | ⚠️ stubbed | seccomp/SIGSYS preload cannot work for Android apps; commands run untracked, [vite-task](https://github.com/voidzero-dev/vite-task) cache sees no accesses (misses, not wrong hits). `vp run` caching effectiveness untested |
| Binding loader | ✅ upstream-ready | `binding/index.cjs` already tries `./vite-plus.android-arm64.node`; tarball injection needs no loader patch. Version must match package exactly |
| [Rolldown](https://github.com/rolldown/rolldown) native binding | ⚠️ dep added | tarball adds `@rolldown/binding-android-arm64@<ROLLDOWN_VERSION>` optionalDependency; that binding exists upstream (SIGILL fix in rolldown 1.2.4) |
| `vp` Node/package-manager management | ❓ untested | `vp env`/`vp install` may try to download glibc Node/pnpm builds or write outside Termux paths. Use Termux `nodejs` until observed |
| `vp dev`/`vp build` in a real project | ❓ untested | the whole point; device checklist below |
| `vp check` (oxlint/oxfmt/tsgolint) | ❓ untested | oxlint/oxfmt ship android-arm64 bindings; tsgolint vendoring unknown |
| Self-update (`vp upgrade`) | ❓ untested | likely downloads a glibc build; update via `apt`/`pacman` instead until proven otherwise |

## Device checklist (first release)

```bash
curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh
vp --version
# in a Vite+ project (e.g. a fresh laravel --go app):
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@1.11.1-termux.2
# or the GitHub release tarball (same contents, name vite-plus):
npm install -D https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/vite-plus-1.11.1-termux.tgz
vp dev        # dev server + HMR on 5173
vp build      # production build
vp check      # lint/format/typecheck
sh tools/probe-device.sh
```

Record results here, flipping rows only for what was observed.
