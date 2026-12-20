#!/usr/bin/env bash
set -euo pipefail
# release-notes.sh — generate categorized GitHub release notes.
#
# Sections: upstream update, Added / Fixed / Changed / Documentation /
# Maintenance / Other (from Conventional Commit subjects since the
# previous release tag), install commands, and an asset table.
# Direct commits to main produce no PR list, so GitHub's generated
# notes would be near-empty; this script is the source instead.
#
# Required env:
#   RELEASE_TAG   e.g. v1.11.1 (mirrors upstream version)
#   VERSION       upstream version, e.g. 19.8.3
#   PKGREL        packaging revision, e.g. 1
#   PRODUCT       display name, e.g. omp
#   PKG_NAME      Termux package name, e.g. omp
#   UPSTREAM_NAME e.g. oh-my-pi
#   UPSTREAM_REPO owner/repo of upstream, e.g. can1357/oh-my-pi
# Optional env:
#   UPSTREAM_COMMIT           pinned upstream commit (linked when set)
#   UPSTREAM_PREVIOUS_VERSION previous upstream version (update line)
#   PREVIOUS_TAG              previous release tag (auto-detected)
#   DIST_DIR                  asset directory for the table (default dist)
#   OUTPUT                    output file (default release-notes.md)
#   REPO                      owner/repo (default $GITHUB_REPOSITORY,
#                             else parsed from the origin remote)

: "${RELEASE_TAG:?RELEASE_TAG is required}"
: "${VERSION:?VERSION is required}"
: "${PKGREL:?PKGREL is required}"
: "${PRODUCT:?PRODUCT is required}"
: "${PKG_NAME:?PKG_NAME is required}"
: "${UPSTREAM_NAME:?UPSTREAM_NAME is required}"
: "${UPSTREAM_REPO:?UPSTREAM_REPO is required}"
DIST_DIR="${DIST_DIR:-dist}"
OUTPUT="${OUTPUT:-release-notes.md}"

repo="${REPO:-${GITHUB_REPOSITORY:-}}"
if [[ -z "$repo" ]]; then
  remote="$(git remote get-url origin 2>/dev/null || true)"
  repo="$(printf '%s' "$remote" | sed -E 's#.*github\.com[:/]##; s#\.git$##')"
fi
[[ "$repo" == */* ]] || { echo "release-notes: cannot determine REPO" >&2; exit 1; }
repo_owner="${repo%%/*}"
repo_name="${repo##*/}"

# Previous release tag: newest tag reachable from HEAD^ that is not the
# tag being released. Falls back to the newest tag overall (scheduled
# runs build from main before the new tag exists).
previous_tag="${PREVIOUS_TAG:-}"
if [[ -z "$previous_tag" ]]; then
  previous_tag="$(git describe --tags --abbrev=0 HEAD^ 2>/dev/null || true)"
  if [[ "$previous_tag" == "$RELEASE_TAG" ]]; then
    previous_tag="$(git describe --tags --abbrev=0 "${RELEASE_TAG}^" 2>/dev/null || true)"
  fi
fi

# Previous upstream version from the previous tag (v<x.y.z>, or the
# pre-rename v<x.y.z>-termux.<n> form).
previous_version="${UPSTREAM_PREVIOUS_VERSION:-}"
if [[ -z "$previous_version" && "$previous_tag" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)(-termux\.|$) ]]; then
  previous_version="${BASH_REMATCH[1]}"
fi

range="HEAD"
[[ -n "$previous_tag" ]] && range="${previous_tag}..HEAD"

# Categorize commit subjects. Conventional types map to Keep-a-Changelog
# style sections; anything else lands in Other. Merge commits and the
# scheduled pins-bump commit are excluded (the upstream section covers
# the bump).
declare -a breaking=() added=() fixed=() changed=() docs=() maintenance=() other=()
while IFS=$'\t' read -r sha subject; do
  [[ -n "$sha" ]] || continue
  case "$subject" in
    "chore: bump "*" (auto-release)"|"chore: bump "*" to "[0-9]*) continue ;;
  esac
  short="${sha:0:7}"
  link="[\`${short}\`](https://github.com/${repo}/commit/${sha})"
  if [[ "$subject" =~ ^([a-z]+)(\([^\)]*\))?(!)?:[[:space:]](.+)$ ]]; then
    type="${BASH_REMATCH[1]}"
    bang="${BASH_REMATCH[3]}"
    scope="${BASH_REMATCH[2]}"
    text="${BASH_REMATCH[4]}"
    if [[ -n "$scope" ]]; then
      entry="- **${scope:1:-1}:** ${text} (${link})"
    else
      entry="- ${text} (${link})"
    fi
    if [[ "$bang" == "!" ]]; then
      breaking+=("$entry")
      continue
    fi
    case "$type" in
      feat) added+=("$entry") ;;
      fix) fixed+=("$entry") ;;
      perf|refactor|style|revert) changed+=("$entry") ;;
      docs) docs+=("$entry") ;;
      chore|ci|build|test) maintenance+=("$entry") ;;
      *) other+=("- ${subject} (${link})") ;;
    esac
  else
    other+=("- ${subject} (${link})")
  fi
done < <(git log --no-merges --reverse --format='%H%x09%s' "$range" 2>/dev/null || true)

section() { # section <title> <entries...>
  local title="$1"; shift
  [[ $# -gt 0 ]] || return 0
  printf '### %s\n\n' "$title"
  printf '%s\n' "$@"
  printf '\n'
}

{
  printf '## What'\''s changed\n\n'

  printf '### ⬆️ Upstream updated\n\n'
  if [[ -n "$previous_version" && "$previous_version" != "$VERSION" ]]; then
    printf -- '- %s **%s → %s** ([upstream release](https://github.com/%s/releases/tag/v%s)' \
      "$UPSTREAM_NAME" "$previous_version" "$VERSION" "$UPSTREAM_REPO" "$VERSION"
  else
    printf -- '- Built from %s **%s** ([upstream release](https://github.com/%s/releases/tag/v%s)' \
      "$UPSTREAM_NAME" "$VERSION" "$UPSTREAM_REPO" "$VERSION"
  fi
  if [[ -n "${UPSTREAM_COMMIT:-}" ]]; then
    printf ', pinned at [`%s`](https://github.com/%s/commit/%s)' \
      "${UPSTREAM_COMMIT:0:7}" "$UPSTREAM_REPO" "$UPSTREAM_COMMIT"
  fi
  printf ').\n\n'

  section "⚠️ Breaking changes" "${breaking[@]+"${breaking[@]}"}"
  section "✨ Added" "${added[@]+"${added[@]}"}"
  section "🐛 Fixed" "${fixed[@]+"${fixed[@]}"}"
  section "🔧 Changed" "${changed[@]+"${changed[@]}"}"
  section "📚 Documentation" "${docs[@]+"${docs[@]}"}"
  section "🧹 Maintenance" "${maintenance[@]+"${maintenance[@]}"}"
  section "📦 Other changes" "${other[@]+"${other[@]}"}"

  total=$(( ${#breaking[@]} + ${#added[@]} + ${#fixed[@]} + ${#changed[@]} \
          + ${#docs[@]} + ${#maintenance[@]} + ${#other[@]} ))
  if [[ "$total" -eq 0 ]]; then
    if [[ -n "$previous_tag" ]]; then
      printf 'Packaging rebuild of %s %s; no packaging-repo changes since `%s`.\n\n' \
        "$PRODUCT" "$VERSION" "$previous_tag"
    else
      printf 'First release of %s %s for Termux.\n\n' "$PRODUCT" "$VERSION"
    fi
  fi

  printf '## Install (Termux, Android arm64)\n\n'
  printf '### Installation script (recommended)\n\n'
  printf '```sh\n'
  printf 'curl -fsSL https://%s.github.io/%s/install.sh | sh\n' "$repo_owner" "$repo_name"
  printf '```\n\n'
  printf '### npm (project-local `vite-plus`)\n\n'
  printf '```sh\n'
  printf 'npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest\n'
  printf '```\n\n'
  printf '### Upgrade — apt (global `vp`)\n\n'
  printf '```sh\n'
  printf 'apt update && apt install --only-upgrade %s\n' "$PKG_NAME"
  printf '```\n\n'
  printf '### Upgrade — termux-pacman (global `vp`)\n\n'
  printf '```sh\n'
  printf 'pacman -Syu %s\n' "$PKG_NAME"
  printf '```\n\n'
  if [[ -d "$DIST_DIR" ]]; then
    printf '## Assets\n\n'
    printf '| File | Size |\n| --- | ---: |\n'
    while IFS= read -r f; do
      size="$(du -h "$f" | cut -f1)"
      printf '| `%s` | %s |\n' "$(basename "$f")" "$size"
    done < <(find "$DIST_DIR" -maxdepth 1 -type f | sort)
    printf '\nVerify downloads against `SHA256SUMS` (`sha256sum -c SHA256SUMS`).\n\n'
  fi

  if [[ -n "$previous_tag" ]]; then
    printf '**Full changelog:** https://github.com/%s/compare/%s...%s\n' \
      "$repo" "$previous_tag" "$RELEASE_TAG"
  fi
} > "$OUTPUT"

echo "release-notes: wrote $OUTPUT (previous tag: ${previous_tag:-none})"
