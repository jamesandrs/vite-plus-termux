#!/usr/bin/env bash
set -euo pipefail
# make-repos.sh <dist-dir> [output-dir]
#
# Generate BOTH repository index sets (apt flat repo + termux-pacman
# sync db) for the packages in <dist-dir>, written into <output-dir>
# (default: <dist-dir> itself). Index files only:
#
#   Packages, Packages.gz, Release                  (apt, flat ./)
#   vite-plus-termux.db{,.tar.gz}, vite-plus-termux.files{,.tar.gz}  (pacman)
#
# They ship as GitHub Release assets next to the .deb/.pkg.tar.xz —
# same layout as omp-termux (no gh-pages). Clients point at
# releases/latest/download, which always serves the newest release's
# indices and packages together, so upgrades just work.
source "$(dirname "$0")/lib/common.sh"

dist_dir="${1:-}"
out_dir="${2:-$dist_dir}"
# Absolutize: subshells cd elsewhere and must still find the output dir
# (CI passes a relative "dist"; a relative out_dir broke tar -czf there).
dist_dir="$(realpath -m "$dist_dir")"
out_dir="$(realpath -m "$out_dir")"
[[ -n "$dist_dir" ]] || die "usage: make-repos.sh <dist-dir> [output-dir]"

"$ROOT_DIR/scripts/make-apt-repo.sh" "$dist_dir" "$out_dir"
"$ROOT_DIR/scripts/make-pacman-repo.sh" "$dist_dir" "$out_dir"
log "repo indices ready: $out_dir (apt + pacman)"
