#!/bin/sh
# Builds highres.dex (needs javac and d8) and the installable zip (needs python3 or zip).
set -e
cd "$(dirname "$0")"
t=$(mktemp -d)
javac --release 8 -d "$t" src/DexHighRes.java 2>/dev/null
d8 --min-api 30 --output "$t" "$t/DexHighRes.class" 2>/dev/null
mv "$t/classes.dex" module/highres.dex
rm -rf "$t"
v=$(sed -n 's/^version=//p' module/module.prop)
out="$PWD/xreal-display-$v.zip"
rm -f "$out"
cd module
if command -v zip >/dev/null; then zip -qr -X "$out" .
else python3 -c 'import sys,os,zipfile
z=zipfile.ZipFile(sys.argv[1],"w",zipfile.ZIP_DEFLATED)
[z.write(os.path.join(d,f)) for d,_,fs in os.walk(".") for f in sorted(fs)]' "$out"; fi
echo "$out"
