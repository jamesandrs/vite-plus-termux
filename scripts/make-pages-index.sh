#!/usr/bin/env bash
set -euo pipefail
# make-pages-index.sh <site-dir> <version> [pkgrel-ignored]
#
# Write the GitHub Pages landing page. Pages hosts only the installer
# (index.html + install.sh, a few KB); the package repository itself
# (indices + .deb/.pkg.tar.xz + npm tarball) stays on GitHub Releases,
# served via releases/latest/download — unlimited download bandwidth,
# and the indices and packages always come from the same release.
site_dir="${1:?usage: make-pages-index.sh <site-dir> <version>}"
version="${2:?usage: make-pages-index.sh <site-dir> <version>}"
# $3 (pkgrel) accepted for compatibility with older pages.yml;
# public versions mirror upstream exactly, so it is not displayed.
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
Current release: <strong>${version}</strong> (mirrors upstream Vite+).</p>
<h2>Install</h2>
<h3>Installation script (recommended, global <code>vp</code>)</h3>
<pre>curl -fsSL https://jamesandrs.github.io/vite-plus-termux/install.sh | sh</pre>
<p>Auto-detects apt vs termux-pacman and registers the
vite-plus-termux repository (flat repo served from GitHub Releases).</p>
<h3>npm (project-local <code>vite-plus</code>)</h3>
<p>Projects also need the android binding in <code>node_modules</code>,
version-matched to the global <code>vp</code>. Run inside each project:</p>
<pre>npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest</pre>
<p>Global <code>vp</code> delegates to the project-local copy; a plain
registry <code>vite-plus</code> dependency fetches upstream's
binding-less build, so the alias entry is mandatory and must
match the global version.</p>
<h3>npm — update <code>vite-plus-core</code></h3>
<p>Existing projects (e.g. the Laravel starter) pin the core in
<code>dependencies.vite</code> and <code>overrides.vite</code>.
Replace both pins with the core the latest Termux build depends on,
then reinstall the project-local build:</p>
<pre>CORE=\$(npm view @jamesandrs/vite-plus-termux@latest dependencies.vite)
npm pkg set "dependencies.vite=\$CORE" "overrides.vite=\$CORE"
npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest</pre>
<h3>Manual repository registration — apt</h3>
<p><code>\$PREFIX/etc/apt/sources.list.d/vite-plus-termux.list</code>:</p>
<pre>deb [trusted=yes arch=aarch64] https://github.com/jamesandrs/vite-plus-termux/releases/latest/download/ ./</pre>
<h3>Manual repository registration — termux-pacman</h3>
<p>Append to <code>\$PREFIX/etc/pacman.conf</code>:</p>
<pre>[vite-plus-termux]
SigLevel = Optional TrustAll
Server = https://github.com/jamesandrs/vite-plus-termux/releases/latest/download</pre>
<h3>Upgrade — apt (global <code>vp</code>)</h3>
<pre>apt update &amp;&amp; apt install --only-upgrade vite-plus</pre>
<h3>Upgrade — termux-pacman (global <code>vp</code>)</h3>
<pre>pacman -Syu vite-plus</pre>
<h3>Upgrade — npm (project-local <code>vite-plus</code>)</h3>
<pre>npm install -D vite-plus@npm:@jamesandrs/vite-plus-termux@latest</pre>
<p>Source and releases:
<a href="https://github.com/jamesandrs/vite-plus-termux">github.com/jamesandrs/vite-plus-termux</a>.</p>
</body>
</html>
EOF
echo "make-pages-index: wrote $site_dir/index.html (${version})"
