#!/usr/bin/env bash
set -euo pipefail
# build.sh — fetch latest trees (auto-resolved), apply Termux transforms, cross-compile
# for aarch64-linux-android (bionic), stage artifacts:
#   $ARTIFACT_DIR/vp                          global CLI (bionic PIE)
#   $ARTIFACT_DIR/vite-plus.android-arm64.node  napi binding for the
#                                             project-local vite-plus
#                                             npm package
#
# Steps, in order (each verified locally before this script existed):
#  1. vt_client_napi cdylib for android, placed in a prebuilt dir with
#     its sha256 appended to vite-task crates/vt/prebuilt.txt;
#     VITE_TASK_PREBUILT_DIR points the main build at it. (Upstream
#     embeds a prebuilt addon per target; none exists for android.)
#  2. cargo build vp_global_cli + vite-plus-cli (rolldown,oxc-node).
#     mimalloc's cmake needs the NDK toolchain file + ABI/platform.
# Auto-detect latest upstream release unless explicitly pinned:
# VITE_PLUS_PINNED=1 or VITE_PLUS_VERSION in env keeps pins.sh fallback.
# Secondary commits + Rust channel come from the resolver (derived
# from the upstream tree at the tag), never hand-pinned.
_explicit_version="${VITE_PLUS_VERSION:-}"
_explicit_artifact_dir="${ARTIFACT_DIR:-}"
source "$(dirname "$0")/lib/common.sh"
if [[ "${VITE_PLUS_PINNED:-0}" != "1" && -z "$_explicit_version" ]]; then
  eval "$("$ROOT_DIR/scripts/resolve-upstream.sh")"
  export VITE_PLUS_VERSION VITE_PLUS_COMMIT ROLLDOWN_COMMIT \
    OXC_NODE_COMMIT VITE_TASK_COMMIT RUST_VERSION
  ARTIFACT_DIR="${_explicit_artifact_dir:-$BUILD_DIR/artifacts/$VITE_PLUS_VERSION}"
  log "auto-detected latest upstream: vite-plus $VITE_PLUS_VERSION ($VITE_PLUS_COMMIT)"
fi

"$ROOT_DIR/scripts/fetch-upstream.sh"
"$ROOT_DIR/scripts/apply-patches.sh"

require_cmd cargo
# vite-task's rust-toolchain.toml pins nightly; without this override
# cargo auto-installs it and the android target is missing there
# (CI run 50483975665: E0463 can't find crate for core). Pin every
# cargo invocation to the stable toolchain from pins.sh.
export RUSTUP_TOOLCHAIN="$RUST_VERSION"
NDK_HOME="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
[[ -n "$NDK_HOME" && -d "$NDK_HOME" ]] || die "set ANDROID_NDK_HOME to an Android NDK ($NDK_VERSION) install"
TOOLCHAIN="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"
[[ -d "$TOOLCHAIN" ]] || die "NDK linux-x86_64 toolchain not found under $NDK_HOME"
CLANG="$TOOLCHAIN/bin/aarch64-linux-android${ANDROID_API}-clang"
[[ -x "$CLANG" ]] || die "NDK clang not found: $CLANG"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$CLANG"
export CC_aarch64_linux_android="$CLANG"
export CXX_aarch64_linux_android="${CLANG}++"
export AR_aarch64_linux_android="$TOOLCHAIN/bin/llvm-ar"
# mimalloc (rolldown binding) builds via cmake. The NDK toolchain
# file reads ANDROID_ABI/ANDROID_PLATFORM as cmake variables, not
# env vars — exporting them silently defaults to armeabi-v7a and
# produces 32-bit ARM objects that fail at link time (verified
# locally 2026-12-19). Use a wrapper toolchain file that sets them.
mkdir -p "$BUILD_DIR"
wrapper_toolchain="$BUILD_DIR/android-arm64-toolchain.cmake"
cat > "$wrapper_toolchain" <<EOF
set(ANDROID_ABI arm64-v8a)
set(ANDROID_PLATFORM android-$ANDROID_API)
include("$NDK_HOME/build/cmake/android.toolchain.cmake")
EOF
export CMAKE_TOOLCHAIN_FILE="$wrapper_toolchain"
export ANDROID_ABI="arm64-v8a"
export ANDROID_PLATFORM="android-$ANDROID_API"

# Sanity: fetched tree must declare the resolved version.
declared="$(sed -n 's/^version = "\([^"]*\)"/\1/p' "$SRC_DIR/crates/vp_global_cli/Cargo.toml" | head -1)"
[[ "$declared" == "$VITE_PLUS_VERSION" ]] \
  || die "vp_global_cli version $declared != resolved $VITE_PLUS_VERSION"

mkdir -p "$ARTIFACT_DIR"
prebuilt_dir="$BUILD_DIR/vt-prebuilt"
mkdir -p "$prebuilt_dir"

log "cargo build vt_client_napi --release --target $RUST_TARGET"
(cd "$VITE_TASK_DIR" && cargo build --release -p vt_client_napi --target "$RUST_TARGET")
napi_so="$VITE_TASK_DIR/target/$RUST_TARGET/release/libvt_client_napi.so"
[[ -f "$napi_so" ]] || die "vt_client_napi cdylib missing: $napi_so"
"$ROOT_DIR/scripts/verify-artifact.sh" "$napi_so"
install -m644 "$napi_so" "$prebuilt_dir/vt-client-napi-aarch64-linux-android.node"
# Register our addon in prebuilt.txt (idempotent: replace prior line).
prebuilt_txt="$VITE_TASK_DIR/crates/vt/prebuilt.txt"
grep -v '^aarch64-linux-android ' "$prebuilt_txt" > "$prebuilt_txt.tmp" || true
printf 'aarch64-linux-android %s https://example.invalid/vt-client-napi-aarch64-linux-android.node\n' \
  "$(sha256_of "$prebuilt_dir/vt-client-napi-aarch64-linux-android.node")" >> "$prebuilt_txt.tmp"
mv "$prebuilt_txt.tmp" "$prebuilt_txt"
export VITE_TASK_PREBUILT_DIR="$prebuilt_dir"

log "cargo build --release -p vp_global_cli -p vite-plus-cli --target $RUST_TARGET (vite-plus $VITE_PLUS_VERSION)"
(cd "$SRC_DIR" && cargo build --release \
  -p vp_global_cli -p vite-plus-cli \
  --features vite-plus-cli/rolldown,vite-plus-cli/oxc-node \
  --target "$RUST_TARGET")

built_vp="$SRC_DIR/target/$RUST_TARGET/release/vp"
built_binding="$SRC_DIR/target/$RUST_TARGET/release/libvite_plus_cli.so"
[[ -x "$built_vp" ]] || die "built vp missing: $built_vp"
[[ -f "$built_binding" ]] || die "built binding missing: $built_binding"
install -m755 "$built_vp" "$ARTIFACT_DIR/vp"
install -m644 "$built_binding" "$ARTIFACT_DIR/vite-plus.android-arm64.node"
"$ROOT_DIR/scripts/verify-artifact.sh" "$ARTIFACT_DIR/vp"
"$ROOT_DIR/scripts/verify-artifact.sh" "$ARTIFACT_DIR/vite-plus.android-arm64.node"
log "built: $ARTIFACT_DIR/vp + vite-plus.android-arm64.node"
