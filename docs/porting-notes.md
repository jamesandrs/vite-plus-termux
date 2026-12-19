# Porting notes

Honest status: **pipeline-ready, not yet device-validated.** The
cross-build was verified locally on the maintainer's machine
(`vp` bionic PIE ~15 MB, binding aarch64 ELF, zero glibc
`DT_NEEDED`); nothing below marked "untested" has been observed on a
phone yet.

## Blocker matrix

| Area | State | Notes |
|---|---|---|
| `vp` binary compile (android) | ✅ local | cfg sed only; bionic PIE |
| napi binding compile (rolldown+oxc-node) | ✅ local | mimalloc needs NDK cmake toolchain vars |
| `vt_client_napi` addon | ✅ local | built for android, fed via `VITE_TASK_PREBUILT_DIR`; stable Rust after artifact-key strip |
| bionic errno | ✅ patched | `__errno()` vs `__errno_location()` |
| fspy file-access tracking | ⚠️ stubbed | seccomp/SIGSYS preload cannot work for Android apps; commands run untracked, vite-task cache sees no accesses (misses, not wrong hits). `vp run` caching effectiveness untested |
| Binding loader | ✅ upstream-ready | `binding/index.cjs` already tries `./vite-plus.android-arm64.node`; tarball injection needs no loader patch. Version must match package exactly |
| Rolldown native binding | ⚠️ dep added | tarball adds `@rolldown/binding-android-arm64@<ROLLDOWN_VERSION>` optionalDependency; that binding exists upstream (SIGILL fix in rolldown 1.2.4) |
| `vp` Node/package-manager management | ❓ untested | `vp env`/`vp install` may try to download glibc Node/pnpm builds or write outside Termux paths. Use Termux `nodejs` until observed |
| `vp dev`/`vp build` in a real project | ❓ untested | the whole point; device checklist below |
| `vp check` (oxlint/oxfmt/tsgolint) | ❓ untested | oxlint/oxfmt ship android-arm64 bindings; tsgolint vendoring unknown |
| Self-update (`vp upgrade`) | ❓ untested | likely downloads a glibc build; update via `pkg`/`pacman` instead until proven otherwise |

## Device checklist (first release)

```bash
curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh
vp --version
# in a Vite+ project (e.g. a fresh laravel --go app):
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@1.11.1-termux.1
# or the GitHub release tarball (same contents, name vite-plus):
npm install -D https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/vite-plus-1.11.1-termux.tgz
vp dev        # dev server + HMR on 5173
vp build      # production build
vp check      # lint/format/typecheck
sh tools/probe-device.sh
```

Record results here, flipping rows only for what was observed.
