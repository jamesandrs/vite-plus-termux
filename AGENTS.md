# AGENTS.md

Termux-only overlay for Vite+ (`vp`), modeled on omp-termux /
laravel-cli-termux. Read `docs/architecture.md` and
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
  committing/pushing; CI confirms, it does not debug. Triggers are
  manual dispatch, release tags, and a daily upstream check —
  commits never build.
- **Honest status**: `docs/porting-notes.md` distinguishes
  pipeline-ready from device-verified.
- **Distribution**: `.deb` + `.pkg.tar.xz` (package `vite-plus`,
  binaries `vp`/`vpr`/`vpx`, dep `nodejs`) + npm tarball asset with
  injected android binding; flat repos as GitHub Release assets via
  `releases/latest/download` (GitHub Pages hosts only the installer
  landing page + install.sh, deployed by pages.yml), unsigned
  (`trusted=yes` /
  `SigLevel = Optional TrustAll`). `.deb` must pass
  `dpkg-deb --info`/`--contents`; pacman pkg must pass `xz -t` with
  `.PKGINFO` size = exact payload bytes.
- **Version lockstep**: global `vp`, npm tarball, and binding are
  the same upstream version, always. The loader enforces it.

## Commands

```bash
make build     # fetch + patch + cross-compile + verify (needs NDK)
make package   # .deb + pacman pkg + npm tarball + SHA256SUMS
make test      # shell unit tests
```
