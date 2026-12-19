# Contributing

Thanks for helping Vite+ run on Termux. House rules keep this repo
sane and the maintainer's GitHub Actions budget intact:

- **One target**: Android arm64 (bionic, API >= 28). Distribution is
  `.deb` + `.pkg.tar.xz` + npm tarball asset, flat repos served as
  GitHub Release assets via `releases/latest/download` (no gh-pages).
- **Fail loud, never silent-skip**: a transform that does not apply,
  an invalid archive, or a glibc DT_NEEDED aborts the build.
- **Test locally before pushing**: verify on a local cross toolchain
  (`make build` with the NDK) before committing. CI is
  manual-dispatch (plus daily upstream check) and confirms; it does
  not debug.
- **Honest status**: do not claim a subsystem works on Termux until
  observed on a device. Update `docs/porting-notes.md`.

## Patches

- Transforms are minimal and anchored to the pinned trees
  (`scripts/lib/pins.sh`). Prefer cfg widening / stubbing a
  Linux-only mechanism over adding Termux-specific features.
- Number new patches sequentially per tree
  (`patches/<tree>/NNNN-*.patch`) and document every one in
  `patches/README.md` (what + why).
- Verify the full series applies cleanly to pristine pinned trees
  and `./tests/run.sh` passes before opening a PR.

## Bug reports

Use the bug report template and attach `tools/probe-device.sh`
output. Device model, Android version, and Termux version matter.
