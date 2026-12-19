#!/usr/bin/env bash
set -euo pipefail
# check-upstream.sh — compare the pinned voidzero-dev/vite-plus version against the
# latest voidzero-dev/vite-plus GitHub release. Used by the daily scheduled
# workflow; locally testable via a mocked API response.
#
# Env:
#   UPSTREAM_RELEASE_JSON  path to a saved GitHub API "latest release"
#                          JSON response (skips the network call)
#   UPSTREAM_API_URL       API endpoint (default: voidzero-dev/vite-plus latest)
#   UPSTREAM_TAG_COMMIT    pre-resolved commit for the latest tag
#                          (skips git ls-remote; for tests)
#   GH_TOKEN               optional, raises API rate limit
#
# Output (key=value lines, also appended to $GITHUB_OUTPUT when set):
#   current=<pinned version>  latest=<upstream version>  tag=<tag>
#   update_available=true|false
#   commit=<tag commit>       (only when update_available=true)
source "$(dirname "$0")/lib/common.sh"

api_url="${UPSTREAM_API_URL:-https://api.github.com/repos/voidzero-dev/vite-plus/releases/latest}"

if [[ -n "${UPSTREAM_RELEASE_JSON:-}" ]]; then
  [[ -f "$UPSTREAM_RELEASE_JSON" ]] || die "UPSTREAM_RELEASE_JSON not found: $UPSTREAM_RELEASE_JSON"
  json="$(cat "$UPSTREAM_RELEASE_JSON")"
else
  require_cmd curl
  auth=()
  [[ -n "${GH_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer $GH_TOKEN")
  json="$(curl -fsSL "${auth[@]}" -H 'Accept: application/vnd.github+json' "$api_url")" \
    || die "failed to query upstream releases: $api_url"
fi

require_cmd python3
tag="$(printf '%s' "$json" | python3 -c \
  'import json,sys; print(json.load(sys.stdin).get("tag_name",""))')" \
  || die "could not parse upstream release JSON"
[[ -n "$tag" ]] || die "upstream release JSON has no tag_name"
latest="${tag#v}"
[[ "$latest" =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]] || die "unexpected upstream tag: $tag"

emit() {
  printf '%s=%s\n' "$1" "$2"
  [[ -n "${GITHUB_OUTPUT:-}" ]] && printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"
  return 0
}

emit current "$VITE_PLUS_VERSION"
emit latest "$latest"
emit tag "$tag"

# Newer only if strictly greater in version order (never downgrade).
newest="$(printf '%s\n%s\n' "$VITE_PLUS_VERSION" "$latest" | sort -V | tail -1)"
if [[ "$latest" == "$VITE_PLUS_VERSION" || "$newest" != "$latest" ]]; then
  emit update_available false
  log "upstream $latest <= pinned $VITE_PLUS_VERSION; nothing to do"
  exit 0
fi

commit="${UPSTREAM_TAG_COMMIT:-}"
if [[ -z "$commit" ]]; then
  require_cmd git
  # Prefer the peeled commit for annotated tags, fall back to the ref.
  commit="$(git ls-remote "$VITE_PLUS_REPO" "refs/tags/$tag^{}" | cut -f1)"
  [[ -n "$commit" ]] || commit="$(git ls-remote "$VITE_PLUS_REPO" "refs/tags/$tag" | cut -f1)"
fi
[[ "$commit" =~ ^[0-9a-f]{40}$ ]] || die "could not resolve commit for upstream tag $tag"

emit update_available true
emit commit "$commit"
log "upstream update available: $VITE_PLUS_VERSION -> $latest ($tag @ $commit)"
