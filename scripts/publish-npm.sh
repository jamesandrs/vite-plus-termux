#!/usr/bin/env bash
set -euo pipefail
# publish-npm.sh — publish @jamesandrs/vite-plus-termux to npm.
#
# Auth: npm trusted publishing (OIDC) in CI — the publish job grants
# id-token: write and npm exchanges it, no token secret. First-ever
# publish cannot use trusted publishing (npm requires the package to
# exist before configuring a trusted publisher), so Jayden publishes
# the first tarball manually with `npm login`, then configures the
# trusted publisher (repo jamesandrs/vite-plus-termux, workflow
# build.yml) on npmjs.com. Locally, a logged-in npm also works.
#
# Idempotent: if the exact version is already on the registry, skip.
# Bootstrap: if the package does not exist on npm at all yet, skip
# with a notice instead of failing — the GitHub release (published
# earlier in the same job) still succeeds cleanly, and its scoped
# tarball is what gets published manually for the first version.
# Once the package exists, a publish failure (e.g. trusted publisher
# misconfigured) fails the job loudly as it should.
source "$(dirname "$0")/lib/common.sh"

require_cmd npm
version="$VITE_PLUS_VERSION-termux.$PKGREL"
tarball="${1:-$DIST_DIR/jamesandrs-vite-plus-termux-$version.tgz}"
[[ -f "$tarball" ]] || die "scoped tarball missing: $tarball (run scripts/package.sh)"

if npm view "@jamesandrs/vite-plus-termux@$version" version >/dev/null 2>&1; then
  log "@jamesandrs/vite-plus-termux@$version already on npm, skipping"
  exit 0
fi

# Package not created yet? Only a 404 means bootstrap is pending;
# any other registry error should not silently skip publishing.
view_err="$(npm view "@jamesandrs/vite-plus-termux" version 2>&1 >/dev/null)" || {
  if grep -qE 'E404|404' <<<"$view_err"; then
    log "@jamesandrs/vite-plus-termux not on npm yet — bootstrap pending, skipping CI publish"
    log "publish $tarball manually once (npm login && npm publish <tarball> --access public),"
    log "then configure the trusted publisher; later releases publish automatically"
    exit 0
  fi
  echo "$view_err" >&2
  die "npm view failed for @jamesandrs/vite-plus-termux (not a 404)"
}

log "npm publish $tarball (public, provenance)"
npm publish "$tarball" --access public --provenance --tag latest
log "published @jamesandrs/vite-plus-termux@$version"
