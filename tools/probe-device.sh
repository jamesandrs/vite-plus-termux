#!/data/data/com.termux/files/usr/bin/sh
# probe-device.sh — collect a Termux device report for vite-plus-termux issues.
# Run on the phone:  sh probe-device.sh 2>&1 | tee probe.txt
set -u

echo "== uname =="
uname -a
echo "== android =="
getprop ro.build.version.release 2>/dev/null | sed 's/^/release: /'
getprop ro.build.version.sdk 2>/dev/null | sed 's/^/sdk: /'
getprop ro.product.model 2>/dev/null | sed 's/^/model: /'
echo "== termux =="
echo "TERMUX_VERSION=${TERMUX_VERSION:-unset}"
echo "PREFIX=${PREFIX:-unset}"
echo "HOME=$HOME"
echo "SHELL=${SHELL:-unset}"
echo "TMPDIR=${TMPDIR:-unset}"
command -v apt >/dev/null 2>&1 && apt list --installed 2>/dev/null | grep -E '^(vite-plus|nodejs|git)/' || true
echo "== vp =="
if command -v vp >/dev/null 2>&1; then
  command -v vp
  ls -l "$(command -v vp)" "$(command -v vpr 2>/dev/null)" "$(command -v vpx 2>/dev/null)" 2>/dev/null || true
  vp --version 2>&1 || echo "vp --version FAILED ($?)"
  vp --help >/dev/null 2>&1 && echo "vp --help OK" || echo "vp --help FAILED ($?)"
else
  echo "vp not on PATH"
fi
echo "== node =="
for t in node npm git; do
  if command -v "$t" >/dev/null 2>&1; then
    echo "$t: $(command -v "$t") $($t --version 2>/dev/null | head -1)"
  else
    echo "$t: missing"
  fi
done
echo "== project-local vite-plus =="
if [ -d node_modules/vite-plus ]; then
  ls node_modules/vite-plus/binding/ 2>/dev/null
  node -e "console.log(require('./node_modules/vite-plus/package.json').version)" 2>&1 || true
else
  echo "no node_modules/vite-plus in $PWD"
fi
