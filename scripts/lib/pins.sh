# pins.sh — GENERATED RECORD / offline fallback for vite-plus-termux build inputs.
# Do NOT hand-bump upstream/secondary versions: builds and the daily
# check resolve latest upstream at run time (scripts/resolve-upstream.sh,
# secondary derived from the upstream tree); the workflow commits the
# resolved values back here as a record. Transforms hard-fail on drift.

# voidzero-dev/vite-plus upstream (tags v<x.y.z>).
VITE_PLUS_VERSION="${VITE_PLUS_VERSION:-1.12.0}"
VITE_PLUS_REPO="${VITE_PLUS_REPO:-https://github.com/voidzero-dev/vite-plus.git}"
VITE_PLUS_COMMIT="${VITE_PLUS_COMMIT:-c3de17cd01ba4b3762c2ac46b1a6e259007c5793}"

# Sub-checkouts pinned by upstream packages/tools/.upstream-versions.json
# at VITE_PLUS_COMMIT. The vite checkout is NOT needed for the cargo
# build; rolldown + oxc-node are path dependencies of the binding.
ROLLDOWN_REPO="${ROLLDOWN_REPO:-https://github.com/rolldown/rolldown.git}"
ROLLDOWN_COMMIT="${ROLLDOWN_COMMIT:-c2591e1ce0bcc1ec828fbdbbba338429e0c7b2c7}"
# Rolldown version bundled in the last released vite-plus (record
# only): make-npm-tarball.sh derives the live value from
# vite-plus-core's bundledVersions.rolldown, since the binding must
# match the rolldown JS core ships.
ROLLDOWN_VERSION="${ROLLDOWN_VERSION:-1.5.1}"
OXC_NODE_REPO="${OXC_NODE_REPO:-https://github.com/oxc-project/oxc-node.git}"
OXC_NODE_COMMIT="${OXC_NODE_COMMIT:-2792491121db09ba654cfa9b764eeb640e00826a}"

# vite-task git dependency, as locked in upstream Cargo.lock
# (prebuilt-* tag commit: artifact deps already materialized).
VITE_TASK_REPO="${VITE_TASK_REPO:-https://github.com/voidzero-dev/vite-task.git}"
VITE_TASK_COMMIT="${VITE_TASK_COMMIT:-dcb0254a24fc47990605f331be952e5bfc3e1162}"

# Rust toolchain: upstream rust-toolchain.toml pins this exact channel.
RUST_VERSION="${RUST_VERSION:-1.100.1}"

# Android target: arm64 only, API 28+ (Android 9), matching omp-termux.
ANDROID_API="${ANDROID_API:-28}"
RUST_TARGET="aarch64-linux-android"
# r30 is the current NDK LTS (30.0.16248370); r31 is still beta.
NDK_VERSION="${NDK_VERSION:-r30}"

# Release/package identity. Package is vite-plus, binaries vp/vpr/vpx
# (vpr/vpx are argv0-dispatched symlinks to vp, as upstream installs).
PKG_NAME="vite-plus"
BIN_NAME="vp"
# Internal apt/pacman packaging revision only. Public versions mirror
# upstream exactly (tag v<VITE_PLUS_VERSION>, npm <VITE_PLUS_VERSION>);
# PKGREL exists so a packaging respin still upgrades installed
# packages. 3 (not 1) so the plain 1.11.1 release upgrades the
# 1.11.1-2 packages shipped as v1.11.1-termux.2 instead of downgrading.
PKGREL="${PKGREL:-1}"
MAINTAINER="${MAINTAINER:-jamesandrs}"
TERMUX_PREFIX="/data/data/com.termux/files/usr"
