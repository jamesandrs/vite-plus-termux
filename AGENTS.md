# AGENTS.md

Termux-only overlay for [Vite+](https://github.com/voidzero-dev/vite-plus) (`vp`), modeled on [omp-termux](https://github.com/jamesandrs/omp-termux) /
[laravel-cli-termux](https://github.com/jamesandrs/laravel-cli-termux). Read `docs/architecture.md` and
`docs/porting-notes.md` before changing the build.

## Rules

- **One target**: Android arm64 (bionic, API >= 28). No glibc/musl/proot
  variants, no x86_64 Termux builds.
- **Fail loud, never silent-skip**: a patch/sed anchor that does not
  match, or a glibc DT_NEEDED, aborts the build.
- **Pins are deliberate**: `scripts/lib/pins.sh` (vite-plus commit,
  rolldown/oxc-node/vite-task sub-pins, Rust, NDK, API). Bumping
  vite-plus means re-deriving sub-pins from upstream
  `.upstream-versions.json` + `Cargo.lock`, rebasing `patches/`, and
  re-running device gates. The daily workflow auto-bumps only
  version/commit; sub-pin drift must fail loud, never publish.
- **Transforms stay minimal and anchored**: cfg sed + three patches.
  Document every transform in `patches/README.md`. fspy stays
  stubbed on android — do not attempt the seccomp preload.
- **Generated output is not source**: `build/`, `dist/`, artifacts
  and packages are disposable; never commit them.
- **Test locally before pushing**: Actions minutes are the
  maintainer's budget. Verify on the local cross toolchain before
  committing/pushing; CI confirms, it does not debug. Rust gate runs
  inside the fetched tree (`cd build/vite-plus && cargo check
  --target aarch64-linux-android`, env from `scripts/build.sh`; no
  Cargo.toml at repo root). Triggers are manual dispatch, release
  tags (`v*`, mirroring upstream), and the daily 00:00 UTC upstream check —
  commits never build.
- **Honest status**: `docs/porting-notes.md` distinguishes
  released from device-verified.
- **Distribution**: `.deb` + `.pkg.tar.xz` (package `vite-plus`,
  binaries `vp`/`vpr`/`vpx`, dep `nodejs`) + npm tarball assets with
  injected android binding + `@jamesandrs/vite-plus-termux` on npm
  (trusted publishing OIDC, `--tag latest`); flat repos
  as GitHub Release assets via
  `releases/latest/download` (GitHub Pages hosts only the installer
  landing page + install.sh, deployed by pages.yml), unsigned
  (`trusted=yes` /
  `SigLevel = Optional TrustAll`). `.deb` must pass
  `dpkg-deb --info`/`--contents`; pacman pkg must pass `xz -t` with
  `.PKGINFO` size = exact payload bytes.
- **Version lockstep**: global `vp`, npm tarball/package, and binding
  are the same upstream version, always. The loader enforces it.
  Public versions mirror upstream exactly (tag `v<ver>`, npm
  `@jamesandrs/vite-plus-termux@<ver>`, no `-termux.<n>` suffix);
  `PKGREL` is internal apt/pacman revision only. Guides use
  `@latest`, never a pinned version.
- **apt, not pkg** in installer and docs. NDK r30 LTS, Node `lts/*`,
  daily upstream check 00:00 UTC, no `actions/cache`, CI failures
  never open issues.

## Commands

Prereqs: rustup with `RUST_VERSION` pin + `aarch64-linux-android`
target, NDK `NDK_VERSION` pin with `ANDROID_NDK_HOME` set, Node
LTS/npm, cmake, `dpkg-deb`/`xz`. Full guide: `CONTRIBUTING.md`.

```bash
make test      # shell unit tests (no upstream trees, no network)
make build     # fetch + patch + cross-compile + verify (needs NDK)
make package   # .deb + pacman pkg + npm tarballs + SHA256SUMS under dist/
```
