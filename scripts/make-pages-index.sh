#!/usr/bin/env bash
set -euo pipefail
# make-pages-index.sh <site-dir> <version> <pkgrel>
#
# Write the GitHub Pages landing page. Pages hosts only the installer
# (index.html + install.sh, a few KB); the package repository itself
# (indices + .deb/.pkg.tar.xz + npm tarball) stays on GitHub Releases,
# served via releases/latest/download — unlimited download bandwidth,
# and the indices and packages always come from the same release.
site_dir="${1:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
version="${2:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
pkgrel="${3:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
mkdir -p "$site_dir"

cat > "$site_dir/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>vite-plus-termux — Vite+ (vp) for Termux</title>
<style>
  body { font-family: system-ui, sans-serif; margin: 2rem auto; max-width: 44rem; padding: 0 1rem; line-height: 1.5; }
  code, pre { background: #f0f0f0; border-radius: 4px; }
  code { padding: 0.1em 0.3em; }
  pre { padding: 0.8rem; overflow-x: auto; }
  @media (prefers-color-scheme: dark) {
    body { background: #111; color: #eee; }
    code, pre { background: #222; }
    a { color: #7ab8ff; }
  }
</style>
</head>
<body>
<h1>vite-plus-termux</h1>
<p><a href="https://github.com/voidzero-dev/vite-plus">Vite+</a> (<code>vp</code>) for Termux on Android arm64 — native bionic
build, apt and termux-pacman packages, auto-updates with upstream.
Current release: <strong>${version}-termux.${pkgrel}</strong>.</p>
<h2>Install</h2>
<pre>curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh</pre>
<p>Auto-detects apt vs termux-pacman and registers the
vite-plus-termux repository (flat repo served from GitHub Releases).
Or register it manually:</p>
<pre># apt — \$PREFIX/etc/apt/sources.list.d/vite-plus-termux.list
deb [trusted=yes arch=aarch64] https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/ ./

# termux-pacman — \$PREFIX/etc/pacman.conf
[vite-plus-termux]
SigLevel = Optional TrustAll
Server = https://github.com/jamesandrs/vite-plus-termux/releases/latest/download</pre>
<p>Projects also need the android binding in <code>node_modules</code>,
version-matched to the global <code>vp</code>:</p>
<pre>npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@${version}-termux.${pkgrel}
# or the GitHub release tarball (same contents, name vite-plus):
npm install -D https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/vite-plus-${version}-termux.tgz</pre>
<p>Global <code>vp</code> delegates to the project-local copy; a plain
registry <code>vite-plus</code> dependency fetches upstream's
binding-less build, so the alias/tarball entry is mandatory and must
match the global version.</p>
<p>Upgrade later with <code>apt update &amp;&amp; apt install --only-upgrade vite-plus</code> or
<code>pacman -Syu vite-plus</code>. Source and releases:
<a href="https://github.com/jamesandrs/vite-plus-termux">github.com/jamesandrs/vite-plus-termux</a>.</p>
</body>
</html>
EOF
echo "make-pages-index: wrote $site_dir/index.html (${version}-termux.${pkgrel})"
