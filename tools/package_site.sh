#!/usr/bin/env bash
# Collects everything for plain static hosting: tools/package_site.sh <folder>. Set SITE_URL to the public address.
set -euo pipefail
cd "$(dirname "$0")/.."; O=${1:?folder}; [ -e "$O" ] && { echo "$O already exists"; exit 1; }
node website/src/build.js; mkdir -p "$O/downloads"; cp -r website/. "$O/"; rm -r "$O/src" "$O/admin.html" "$O/assets/js/admin.js"; cp -r build/web "$O/game"; touch "$O/.nojekyll"
cp build/android/StickmanMayhem.apk "$O/downloads/StickmanMayhem-android.apk"; cp build/windows/StickmanMayhem-windows.zip build/linux/StickmanMayhem-linux.zip "$O/downloads/"
node -e 'const fs=require("fs"),c=require("crypto");const seen=new Set();for(const r of JSON.parse(fs.readFileSync(process.argv[1]+"/data/releases.json")).releases){if(seen.has(r.platform))continue;seen.add(r.platform);/* newest first; older versions are only listed */const f=process.argv[1]+"/"+r.url;if(!fs.existsSync(f))continue;if(c.createHash("sha256").update(fs.readFileSync(f)).digest("hex")!==r.sha256){console.error("Checksum differs: "+f+". Run node tools/release_manifest.js");process.exit(1)}console.log("verified",r.url)}' "$O"
rm -f website/sitemap.xml; env -u SITE_URL node website/src/build.js >/dev/null # leave the working copy as it was
