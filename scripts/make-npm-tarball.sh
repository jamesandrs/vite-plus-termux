#!/usr/bin/env bash
set -euo pipefail
# make-npm-tarball.sh — repack the upstream vite-plus npm package with
# our android-arm64 binding injected:
#   dist/vite-plus-<ver>.tgz
#
# Why: projects resolve vite-plus from node_modules, and the binding
# loader (binding/index.cjs) already has an android-arm64 branch —
# first ./vite-plus.android-arm64.node next to it, then the
# @voidzero-dev/vite-plus-android-arm64 optional package upstream
# never publishes. Injecting the .node into the tarball satisfies the
# first branch with zero loader patches. Version must match exactly:
# the loader enforces binding/package version equality when
# NAPI_RS_ENFORCE_VERSION_CHECK is set, and vp delegates to the
# project-local copy.
#
# Also adds optionalDependency @rolldown/binding-android-arm64 at
# the rolldown version derived from vite-plus-core's
# bundledVersions: the bundled rolldown JS needs its native
# binding, and upstream's optional deps list every platform except
# android. (That binding exists upstream and is android-ready.)
#
# Users:  npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest
# Also emits dist/jamesandrs-vite-plus-termux-<ver>.tgz: same
# contents, package renamed @jamesandrs/vite-plus-termux, version
# mirroring upstream exactly (<ver>, no -termux suffix), published
# to npm (scripts/publish-npm.sh).
source "$(dirname "$0")/lib/common.sh"

binding="$ARTIFACT_DIR/vite-plus.android-arm64.node"
[[ -f "$binding" ]] || die "binding missing: $binding (run scripts/build.sh)"
"$ROOT_DIR/scripts/verify-artifact.sh" "$binding"
require_cmd npm
require_cmd tar
require_cmd python3

mkdir -p "$DIST_DIR"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

log "npm pack vite-plus@$VITE_PLUS_VERSION"
(cd "$stage" && npm pack --silent "vite-plus@$VITE_PLUS_VERSION" >/dev/null)
tarball="$(ls "$stage"/vite-plus-*.tgz)"
mkdir -p "$stage/pkg"
tar -xzf "$tarball" -C "$stage/pkg"
[[ -d "$stage/pkg/package/binding" ]] \
  || die "upstream tarball layout changed: no package/binding (anchor drift?)"
[[ -f "$stage/pkg/package/binding/index.cjs" ]] \
  || die "upstream tarball layout changed: no binding/index.cjs (anchor drift?)"
grep -q 'vite-plus.android-arm64.node' "$stage/pkg/package/binding/index.cjs" \
  || die "binding loader lost its android-arm64 branch (anchor drift?)"

declared="$(python3 -c "import json;print(json.load(open('$stage/pkg/package/package.json'))['version'])")"
[[ "$declared" == "$VITE_PLUS_VERSION" ]] \
  || die "npm vite-plus version $declared != resolved $VITE_PLUS_VERSION"

install -m644 "$binding" "$stage/pkg/package/binding/vite-plus.android-arm64.node"
# Rolldown version derived from upstream manifests — never a
# hand-maintained ROLLDOWN_VERSION pin. The bundled rolldown loader
# (in vite-plus-core, reached via the tarball's `vite` alias dep)
# leaves the android-arm64 branch on @rolldown/binding-android-arm64
# with a version guard equal to core's bundledVersions.rolldown.
# (Deriving from the tarball's optionalDependencies never worked:
# upstream lists only @voidzero-dev/vite-plus-<platform> there.)
core_spec="$(python3 -c "
import json
vite=json.load(open('$stage/pkg/package/package.json')).get('dependencies',{}).get('vite','')
print(vite[4:] if vite.startswith('npm:') else '')
")"
ROLLDOWN_VERSION=""
if [[ -n "$core_spec" ]]; then
  ROLLDOWN_VERSION="$(npm view "$core_spec" bundledVersions.rolldown 2>/dev/null || true)"
fi
if [[ ! "$ROLLDOWN_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  # Fallback: platform binding pins in optionalDependencies, if
  # upstream ever lists them there again.
  ROLLDOWN_VERSION="$(python3 -c "
import json
deps=json.load(open('$stage/pkg/package/package.json')).get('optionalDependencies',{})
vals={v for k,v in deps.items() if k.startswith('@rolldown/binding-')}
print(vals.pop() if len(vals)==1 else '')
")"
fi
[[ "$ROLLDOWN_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
  || die "could not derive rolldown version from core bundledVersions ($core_spec)"
log "derived rolldown version: $ROLLDOWN_VERSION"
export ROLLDOWN_VERSION
python3 - "$stage/pkg/package/package.json" "$ROLLDOWN_VERSION" <<'PY'
import json, sys
path, rolldown = sys.argv[1], sys.argv[2]
pkg = json.load(open(path))
deps = pkg.setdefault("optionalDependencies", {})
deps["@rolldown/binding-android-arm64"] = rolldown
json.dump(pkg, open(path, "w"), indent=2)
open(path, "a").write("\n")
PY

out="$DIST_DIR/vite-plus-$VITE_PLUS_VERSION.tgz"
tar --sort=name --owner=0 --group=0 --numeric-owner -czf "$out" -C "$stage/pkg" package
# Validation gate: binding present, package.json parses, version exact.
# Capture the listing first: piping tar into an early-exit grep under
# pipefail kills tar with SIGPIPE (141) once grep matches the binding
# entry early and tar is still decompressing the 40MB binding
# (CI run 50484296871, Package step).
listing="$(tar -tzf "$out")"
grep -qx 'package/binding/vite-plus.android-arm64.node' <<<"$listing" \
  || die "repacked tarball missing android binding: $out"
tar -xzOf "$out" package/package.json | python3 -c "
import json,sys
pkg=json.load(sys.stdin)
assert pkg['version']=='$VITE_PLUS_VERSION', pkg['version']
assert pkg['optionalDependencies']['@rolldown/binding-android-arm64']=='$ROLLDOWN_VERSION'
" || die "repacked tarball package.json validation failed: $out"
log "npm tarball: $out"

# Scoped npm-registry variant: rename only; the version mirrors
# upstream exactly. A packaging respin of the same upstream version
# therefore cannot republish to npm (publish-npm.sh skips the
# existing version) — it ships via the GitHub release / apt /
# pacman instead, where PKGREL drives the upgrade.
python3 - "$stage/pkg/package/package.json" "$VITE_PLUS_VERSION" <<'PYEOF'
import json, sys
path, ver = sys.argv[1], sys.argv[2]
pkg = json.load(open(path))
pkg["name"] = "@jamesandrs/vite-plus-termux"
pkg["version"] = ver
pkg.setdefault("publishConfig", {})["access"] = "public"
# Provenance validation: npm rejects --provenance when
# repository.url does not match the publishing workflow repo.
# Upstream tarball points at voidzero-dev/vite-plus.
pkg["repository"] = {"type": "git", "url": "git+https://github.com/jamesandrs/vite-plus-termux.git"}
json.dump(pkg, open(path, "w"), indent=2)
open(path, "a").write("\n")
PYEOF
scoped="$DIST_DIR/jamesandrs-vite-plus-termux-$VITE_PLUS_VERSION.tgz"
tar --sort=name --owner=0 --group=0 --numeric-owner -czf "$scoped" -C "$stage/pkg" package
listing="$(tar -tzf "$scoped")"
grep -qx 'package/binding/vite-plus.android-arm64.node' <<<"$listing" \
  || die "scoped tarball missing android binding: $scoped"
tar -xzOf "$scoped" package/package.json | python3 -c "
import json,sys
pkg=json.load(sys.stdin)
assert pkg['name']=='@jamesandrs/vite-plus-termux', pkg['name']
assert pkg['version']=='$VITE_PLUS_VERSION', pkg['version']
" || die "scoped tarball package.json validation failed: $scoped"
log "npm scoped tarball: $scoped"
