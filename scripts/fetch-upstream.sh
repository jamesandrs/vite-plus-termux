#!/usr/bin/env bash
set -euo pipefail
# fetch-upstream.sh — clone the pinned trees into $BUILD_DIR:
#   build/vite-plus/         voidzero-dev/vite-plus @ VITE_PLUS_COMMIT
#     rolldown/              rolldown @ ROLLDOWN_COMMIT (path dep)
#     oxc-node/              oxc-node @ OXC_NODE_COMMIT (path dep)
#   build/vite-task-patched/ vite-task @ VITE_TASK_COMMIT (patched by
#                            apply-patches.sh; [patch] section in
#                            vite-plus/Cargo.toml points here)
# Idempotent; a tree at the wrong commit is reset. The vite checkout
# upstream's sync-remote fetches is not needed for the cargo build.
source "$(dirname "$0")/lib/common.sh"

require_cmd git
mkdir -p "$BUILD_DIR"

clone_pinned() { # clone_pinned <repo> <commit> <dest> <label>
  local repo="$1" commit="$2" dest="$3" label="$4"
  if [[ -d "$dest/.git" ]]; then
    local current
    current="$(git -C "$dest" rev-parse HEAD 2>/dev/null || echo none)"
    if [[ "$current" == "$commit" ]]; then
      log "$label already at $commit ($dest)"
      return 0
    fi
    warn "$label at $current, want $commit — refetching"
    rm -rf "$dest"
  fi
  # CI cache restore may recreate $dest/target before this clone runs,
  # and git clone refuses a non-empty destination. Park it aside.
  local parked=""
  if [[ -d "$dest" && ! -d "$dest/.git" ]]; then
    local extra
    extra="$(find "$dest" -mindepth 1 -maxdepth 1 ! -name target -print -quit)"
    [[ -z "$extra" ]] || die "$dest exists without .git and contains unexpected entry: $extra"
    if [[ -d "$dest/target" ]]; then
      parked="$BUILD_DIR/.target-cache-parked-$(basename "$dest")"
      rm -rf "$parked"
      mv "$dest/target" "$parked"
      log "parked cached cargo target dir aside for clone ($label)"
    fi
    rmdir "$dest"
  fi
  log "cloning $label $repo @ $commit"
  git clone --filter=blob:none --no-checkout "$repo" "$dest"
  git -C "$dest" checkout --quiet "$commit"
  if [[ -n "$parked" ]]; then
    mv "$parked" "$dest/target"
    log "restored cached cargo target dir ($label)"
  fi
  local actual
  actual="$(git -C "$dest" rev-parse HEAD)"
  [[ "$actual" == "$commit" ]] || die "$label checkout mismatch: got $actual want $commit"
}

clone_pinned "$VITE_PLUS_REPO" "$VITE_PLUS_COMMIT" "$SRC_DIR" "vite-plus"
# Secondary commits are derived from the fetched upstream tree itself
# (.upstream-versions.json + Cargo.lock), so a new upstream release
# needs no hand-derived sub-pins. Env/pins values are only fallbacks
# if upstream drops those files.
if [[ -f "$SRC_DIR/packages/tools/.upstream-versions.json" ]]; then
  derived="$(python3 - "$SRC_DIR/packages/tools/.upstream-versions.json" <<'PYEOF'
import json,sys
d=json.load(open(sys.argv[1]))
for key,var in (("rolldown","ROLLDOWN_COMMIT"),("oxc-node","OXC_NODE_COMMIT")):
    h=d.get(key,{}).get("hash","")
    if len(h)==40: print(f"{var}={h}")
PYEOF
)"
  [[ -n "$derived" ]] && eval "$derived"
fi
if [[ -f "$SRC_DIR/Cargo.lock" ]]; then
  vt="$(grep -o 'vite-task\.git?tag=[^#"]*#[0-9a-f]\{40\}' "$SRC_DIR/Cargo.lock" | head -1 | sed 's/.*#//')"
  [[ "$vt" =~ ^[0-9a-f]{40}$ ]] && VITE_TASK_COMMIT="$vt"
fi
export ROLLDOWN_COMMIT OXC_NODE_COMMIT VITE_TASK_COMMIT
log "derived secondary: rolldown $ROLLDOWN_COMMIT oxc-node $OXC_NODE_COMMIT vite-task $VITE_TASK_COMMIT"
clone_pinned "$ROLLDOWN_REPO" "$ROLLDOWN_COMMIT" "$SRC_DIR/rolldown" "rolldown"
clone_pinned "$OXC_NODE_REPO" "$OXC_NODE_COMMIT" "$SRC_DIR/oxc-node" "oxc-node"
clone_pinned "$VITE_TASK_REPO" "$VITE_TASK_COMMIT" "$VITE_TASK_DIR" "vite-task"
log "upstream ready: vite-plus $VITE_PLUS_VERSION ($VITE_PLUS_COMMIT)"
