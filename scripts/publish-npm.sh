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
source "$(dirname "$0")/lib/common.sh"

require_cmd npm
version="$VITE_PLUS_VERSION-termux.$PKGREL"
tarball="${1:-$DIST_DIR/jamesandrs-vite-plus-termux-$version.tgz}"
[[ -f "$tarball" ]] || die "scoped tarball missing: $tarball (run scripts/package.sh)"

if npm view "@jamesandrs/vite-plus-termux@$version" version >/dev/null 2>&1; then
  log "@jamesandrs/vite-plus-termux@$version already on npm, skipping"
  exit 0
fi

log "npm publish $tarball (public, provenance)"
npm publish "$tarball" --access public --provenance
log "published @jamesandrs/vite-plus-termux@$version"
