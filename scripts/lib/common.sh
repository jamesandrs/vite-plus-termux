# common.sh — shared helpers. Sourced by scripts/*.sh; not executed directly.
# shellcheck shell=bash

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=scripts/lib/pins.sh
source "$ROOT_DIR/scripts/lib/pins.sh"

BUILD_DIR="${BUILD_DIR:-$ROOT_DIR/build}"
SRC_DIR="${SRC_DIR:-$BUILD_DIR/vite-plus}"
VITE_TASK_DIR="${VITE_TASK_DIR:-$BUILD_DIR/vite-task-patched}"
DIST_DIR="${DIST_DIR:-$ROOT_DIR/dist}"
ARTIFACT_DIR="${ARTIFACT_DIR:-$BUILD_DIR/artifacts/$VITE_PLUS_VERSION}"

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}
