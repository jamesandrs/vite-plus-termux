#!/usr/bin/env bash
set -euo pipefail
# check-upstream.sh — is there a newer upstream vite-plus than our latest
# published release? Purely latest-driven: upstream side comes from
# resolve-upstream.sh (max of releases/latest and highest semver tag),
# our side from this repo's own highest release tag — NOT from a
# manually pinned version in pins.sh.
#
# Env: same mocks as resolve-upstream.sh, plus
#   CURRENT_VERSION  override our latest released version (tests)
#
# Output (key=value, also appended to $GITHUB_OUTPUT when set):
#   current=<our latest>  latest=<upstream>  tag=<tag>  commit=<sha>
#   update_available=true|false + ROLLDOWN/OXC_NODE/VITE_TASK commits + RUST_VERSION
source "$(dirname "$0")/lib/common.sh"

VITE_PLUS_VERSION_FALLBACK="$VITE_PLUS_VERSION"
resolved="$("$ROOT_DIR/scripts/resolve-upstream.sh")"
eval "$resolved"
latest="$VITE_PLUS_VERSION"
commit="$VITE_PLUS_COMMIT"

current="${CURRENT_VERSION:-}"
if [[ -z "$current" ]]; then
  current="$(git -C "$ROOT_DIR" tag --list 'v*' 2>/dev/null \
    | sed -n 's/^v\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\).*/\1/p' \
    | sort -V | tail -1 || true)"
fi
# No local tags (shallow/offline): fall back to the generated record.
[[ -n "$current" ]] || current="$VITE_PLUS_VERSION_FALLBACK"

emit() {
  printf '%s=%s\n' "$1" "$2"
  [[ -n "${GITHUB_OUTPUT:-}" ]] && printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"
  return 0
}

emit current "$current"
emit latest "$latest"
emit tag "v$latest"
emit commit "$commit"
[[ -n "${ROLLDOWN_COMMIT:-}" ]] && emit rolldown_commit "$ROLLDOWN_COMMIT"
[[ -n "${OXC_NODE_COMMIT:-}" ]] && emit oxc_node_commit "$OXC_NODE_COMMIT"
[[ -n "${VITE_TASK_COMMIT:-}" ]] && emit vite_task_commit "$VITE_TASK_COMMIT"
[[ -n "${RUST_VERSION:-}" ]] && emit rust_version "$RUST_VERSION"

newest="$(printf '%s\n%s\n' "$current" "$latest" | sort -V | tail -1)"
if [[ "$latest" == "$current" || "$newest" != "$latest" ]]; then
  emit update_available false
  log "upstream $latest <= our latest release $current; nothing to do"
  exit 0
fi
emit update_available true
log "upstream update available: $current -> $latest (v$latest @ $commit)"
