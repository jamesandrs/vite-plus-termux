#!/usr/bin/env bash
set -euo pipefail
# apply-patches.sh — Termux transforms for the pinned trees. Fail loud
# on drift: a transform that no longer matches means upstream moved an
# anchor; stop and rebase instead of shipping a silently broken build.
#
# Two kinds of transform, documented in patches/README.md:
#  1. Mechanical sed (too many files for a reviewable .patch):
#     `target_os = "linux"` -> `any(target_os = "linux",
#     target_os = "android")` in vite-plus crates + binding src, and in
#     vite-task crates. Android is a Linux kernel with bionic libc;
#     upstream cfg gates simply never list it. Nested any() inside an
#     existing any() is valid cfg.
#     Plus: strip `artifact = "bin"|"cdylib"` keys from vite-task
#     manifests so stable cargo can parse the workspace when building
#     vt_client_napi (artifact deps need nightly -Z bindeps; the
#     crates using them are benchmarks/tests we never build).
#  2. Real patches in patches/{vite-plus,vite-task}/*.patch, applied
#     with git apply (reverse-check = already applied, re-runnable).
source "$(dirname "$0")/lib/common.sh"

require_cmd git
[[ -d "$SRC_DIR/.git" ]] || die "vite-plus tree missing: $SRC_DIR (run scripts/fetch-upstream.sh)"
[[ -d "$VITE_TASK_DIR/.git" ]] || die "vite-task tree missing: $VITE_TASK_DIR (run scripts/fetch-upstream.sh)"

sed_android_cfg() { # sed_android_cfg <dir> <label> [optional]
  local dir="$1" label="$2" optional="${3:-}" files
  files="$(grep -rln 'target_os = "linux"' "$dir" --include='*.rs' --include='Cargo.toml' || true)"
  # crates/fspy/src/lib.rs is owned by 0002 (linux impl vs android stub
  # split); sedding it would undo the split and break re-runs.
  files="$(printf '%s\n' "$files" | grep -vx "$VITE_TASK_DIR/crates/fspy/src/lib.rs" || true)"
  if [[ -z "$files" ]]; then
    # Already transformed (or upstream added android themselves).
    # Optional dirs (binding src has no OS cfg at the pin — verified
    # in CI run 50483726203) may legitimately have neither anchor.
    if [[ "$optional" == "optional" ]]; then
      log "$label: no linux/android cfg anchors, sed skipped (optional)"
      return 0
    fi
    grep -rqs 'target_os = "android"' "$dir" \
      || die "$label: no linux cfg anchors and no android cfg — anchor drift?"
    log "$label: android cfg already present, sed skipped"
    return 0
  fi
  # shellcheck disable=SC2086
  # Negative lookahead: skip anchors a previous run already widened,
  # so re-running on a transformed tree is a no-op (idempotent).
  printf '%s\n' "$files" | xargs perl -i -pe \
    's/target_os = "linux"(?!, target_os = "android"\))/any(target_os = "linux", target_os = "android")/g'
  log "$label: android cfg sed applied ($(printf '%s\n' "$files" | wc -l) files)"
}

sed_android_cfg "$SRC_DIR/crates" "vite-plus crates"
sed_android_cfg "$SRC_DIR/packages/cli/binding/src" "vite-plus binding" optional
# vite-plus workspace Cargo.toml target-scoped dep blocks, if any.
if grep -q 'target_os = "linux"' "$SRC_DIR/Cargo.toml"; then
  perl -i -pe 's/target_os = "linux"(?!, target_os = "android"\))/any(target_os = "linux", target_os = "android")/g' "$SRC_DIR/Cargo.toml"
fi
sed_android_cfg "$VITE_TASK_DIR/crates" "vite-task crates"

# Stable-cargo manifest parse for vt_client_napi (see header).
for f in "$VITE_TASK_DIR/Cargo.toml" \
         "$VITE_TASK_DIR/crates/fspy_elf_loader_tests/Cargo.toml" \
         "$VITE_TASK_DIR/crates/vt_bin/Cargo.toml"; do
  [[ -f "$f" ]] || die "vite-task manifest missing (anchor drift?): $f"
  sed -i -E 's/, artifact = "(bin|cdylib)"//g; s/, target = "[^"]+"( \})/\1/g' "$f"
done
log "vite-task: artifact-dep keys stripped for stable cargo"

apply_series() { # apply_series <tree> <patch-dir> <label>
  local tree="$1" dir="$2" label="$3"
  shopt -s nullglob
  local patches=("$dir"/*.patch)
  [[ ${#patches[@]} -gt 0 ]] || die "no patches found under $dir"
  local patch name
  for patch in "${patches[@]}"; do
    name="$(basename "$patch")"
    if git -C "$tree" apply --reverse --check "$patch" 2>/dev/null; then
      log "patch already applied: $label/$name"
    elif git -C "$tree" apply --check "$patch" 2>/dev/null; then
      git -C "$tree" apply "$patch"
      log "patch applied: $label/$name"
    else
      die "patch does not apply (anchor drift?): $label/$name — rebase the series"
    fi
  done
}

apply_series "$SRC_DIR" "$ROOT_DIR/patches/vite-plus" "vite-plus"
apply_series "$VITE_TASK_DIR" "$ROOT_DIR/patches/vite-task" "vite-task"
log "patch series OK"
