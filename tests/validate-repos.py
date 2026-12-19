"""Validate generated flat apt+pacman repo indices (dummy 1.2.3 packages).

Indices live in the dist dir next to the packages and ship as GitHub
Release assets; Filename/%FILENAME% are bare basenames.
"""
import gzip
import hashlib
import pathlib
import sys
import tarfile

dist = pathlib.Path(sys.argv[1])
deb = dist / "vite-plus_1.2.3_aarch64.deb"
pkg = dist / "vite-plus-1.2.3-1-aarch64.pkg.tar.xz"
assert deb.exists() and pkg.exists()

packages = (dist / "Packages").read_text()
assert "Package: vite-plus" in packages, packages
assert "Filename: vite-plus_1.2.3_aarch64.deb" in packages, packages
assert f"Size: {deb.stat().st_size}" in packages, packages
assert f"SHA256: {hashlib.sha256(deb.read_bytes()).hexdigest()}" in packages
assert gzip.decompress((dist / "Packages.gz").read_bytes()).decode() == packages

release = (dist / "Release").read_text()
assert "Origin: vite-plus-termux" in release and "Architectures: aarch64" in release
for name in ("Packages", "Packages.gz"):
    data = (dist / name).read_bytes()
    assert f"{hashlib.sha256(data).hexdigest()} {len(data)} {name}" in release, release

for dbname in ("vite-plus-termux.db.tar.gz", "vite-plus-termux.db"):
    with tarfile.open(dist / dbname) as db:
        desc = db.extractfile("vite-plus-1.2.3-1/desc").read().decode()
    assert "%FILENAME%\nvite-plus-1.2.3-1-aarch64.pkg.tar.xz" in desc, desc
    assert "%ISIZE%\n32" in desc and "%ARCH%\naarch64" in desc, desc
    sha = hashlib.sha256(pkg.read_bytes()).hexdigest()
    assert f"%SHA256SUM%\n{sha}" in desc, desc
    assert f"%CSIZE%\n{pkg.stat().st_size}" in desc, desc
with tarfile.open(dist / "vite-plus-termux.files.tar.gz") as db:
    files = db.extractfile("vite-plus-1.2.3-1/files").read().decode()
assert "data/data/com.termux/files/usr/bin/vp" in files, files
print("repos validated")
