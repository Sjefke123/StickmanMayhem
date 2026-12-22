#!/usr/bin/env bash
# Builds everything: tools/build.sh [android] [aab] [web] [windows] [linux]   (default: all)
# Do not run two Android builds at the same time: Godot uses one temporary file for both.
# Needs Godot 4.5.1 + export templates; for Android also Java 17+, apksigner, aapt2, bundletool and tools/setup_signing.sh.
set -euo pipefail
cd "$(dirname "$0")/.."; ROOT=$PWD; G="${GODOT:-godot}"; T="${*:-android debug aab web windows linux}"
python3 tools/export_presets.py >/dev/null; mkdir -p build/{android,web,windows,linux}
exp() { local l; l=$(mktemp); echo "== $1"; rm -f "$ROOT/$3"; timeout 280 "$G" --headless --path game "$2" "$1" "$ROOT/$3" >"$l" 2>&1 || true; grep -E '^(ERROR|SCRIPT ERROR|WARNING: .*export)' "$l" | sort | uniq -c | head -8 || true; [ -s "$3" ] || { tail -30 "$l"; echo "export failed: $1"; exit 1; }; }
if [[ " $T " =~ \ (android|aab|debug)\  ]]; then
  tools/patch_android_template.sh
  S="${SM_SIGNING_DIR:-$HOME/stickman-signing}"; set -a; [ -f "$S/signing.env" ] && . "$S/signing.env"; set +a
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$S/release.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER="${SM_KEY_ALIAS:-}" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${SM_KEY_PASSWORD:-}"
fi
for t in $T; do case $t in
  android) exp Android --export-release build/android/StickmanMayhem.apk; rm -f build/android/*.idsig; apksigner verify --min-sdk-version 24 build/android/StickmanMayhem.apk ;;
  debug) exp "Android Debug" --export-debug build/android/StickmanMayhem-debug.apk; rm -f build/android/*.idsig ;;
  aab) W=$(mktemp -d); exp "Android Bundle" --export-release build/android/base.apk; mv build/android/base.apk "$W/base.apk"; rm -f build/android/*.idsig
    # Godot's resource table names an unused themed_icon.xml that it does not ship; aapt2 refuses that, so give it the normal icon.
    (cd "$W"; unzip -q base.apk res/mipmap-anydpi-v26/icon.xml; cp res/mipmap-anydpi-v26/icon.xml res/mipmap-anydpi-v26/themed_icon.xml; zip -q base.apk res/mipmap-anydpi-v26/themed_icon.xml)
    aapt2 convert --output-format proto -o "$W/proto.apk" "$W/base.apk"; mkdir "$W/m"; (cd "$W/m"; unzip -q ../proto.apk; rm -rf META-INF; mkdir -p manifest dex; mv AndroidManifest.xml manifest/; mv classes*.dex dex/; mkdir root; for f in *; do case $f in manifest|dex|root|lib|res|assets|resources.pb) ;; *) mv "$f" root/;; esac; done; rmdir root 2>/dev/null || true; zip -q -r ../base.zip .)
    rm -f build/android/StickmanMayhem.aab; java -jar "${BUNDLETOOL:-/opt/adl/bundletool.jar}" build-bundle --modules="$W/base.zip" --output=build/android/StickmanMayhem.aab
    jarsigner -keystore "$S/release.keystore" -storepass:env SM_KEY_PASSWORD -sigalg SHA256withRSA -digestalg SHA-256 build/android/StickmanMayhem.aab "$SM_KEY_ALIAS" >/dev/null; java -jar "${BUNDLETOOL:-/opt/adl/bundletool.jar}" validate --bundle=build/android/StickmanMayhem.aab >/dev/null; rm -r "${W:?}" ;;
  web) exp Web --export-release build/web/index.html ;;
  windows) exp Windows --export-release build/windows/StickmanMayhem.exe; (cd build/windows; rm -f StickmanMayhem-windows.zip; zip -q -9 StickmanMayhem-windows.zip StickmanMayhem.exe) ;;
  linux) exp Linux --export-release build/linux/StickmanMayhem.x86_64; (cd build/linux; rm -f StickmanMayhem-linux.zip; zip -q -9 StickmanMayhem-linux.zip StickmanMayhem.x86_64) ;;
esac; done
ls -la build/*/ | awk '$5>0{print $5,$9}'
