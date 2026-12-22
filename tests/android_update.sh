#!/usr/bin/env bash
# Updates the game from inside the game on a device or emulator: Skip/OK screen, download, check, Android's own install question.
# Usage: tests/android_update.sh <debug apk> <output dir>
set -u
APK=$1; OUT=$2; P=com.stickmanmayhem.game; A=$P/com.godot.game.GodotApp; mkdir -p "$OUT"; R="$OUT/result.txt"; : > "$R"; FAIL=0
ok() { if [ "$1" = 0 ]; then echo "ok    $2" | tee -a "$R"; else echo "FAIL  $2" | tee -a "$R"; FAIL=1; fi; }
shot() { adb exec-out screencap -p > "$OUT/$1.png"; python3 -c "from PIL import Image; i=Image.open('$OUT/$1.png').convert('RGB'); i.thumbnail((640,640)); i.save('$OUT/$1.jpg',quality=45)"; }
log() { for _ in $(seq "$2"); do adb logcat -d | grep -q "$1" && return 0; sleep 2; done; return 1; }
tapon() { # taps the first button on the screen whose text matches
  for _ in $(seq 15); do adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml > "$OUT/u.xml"
    xy=$(python3 - "$OUT/u.xml" "$1" <<'PY'
import re,sys
for n in re.findall(r'<node [^>]*>',open(sys.argv[1],errors='replace').read()):
    t=re.search(r' text="([^"]*)"',n); b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n)
    if t and b and re.fullmatch(sys.argv[2],t[1],re.I): a=list(map(int,b.groups())); print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
); [ -n "$xy" ] && { adb shell input tap $xy; return 0; }; sleep 2; done; return 1; }
python3 - "$APK" <<'PY' &
import hashlib,http.server,json,sys
b=open(sys.argv[1],'rb').read(); h=hashlib.sha256(b).hexdigest()
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        d=b if self.path=='/dl.apk' else json.dumps({'release':{'platform':'android','version':'9.9.9','version_code':999,'changelog':'Test','size':len(b),'sha256':h,'url':'/dl.apk'}} if 'release/latest' in self.path else {}).encode()
        self.send_response(200); self.send_header('Content-Length',str(len(d))); self.end_headers(); self.wfile.write(d)
http.server.ThreadingHTTPServer(('0.0.0.0',8099),H).serve_forever()
PY
SRV=$!; trap 'kill $SRV' EXIT
adb shell settings put global hide_error_dialogs 1; adb shell settings put secure immersive_mode_confirmations confirmed; adb logcat -G 8M
adb shell wm size 720x1600; adb shell wm density 280; sleep 8
echo "device: Android $(adb shell getprop ro.build.version.release | tr -d '\r')" | tee -a "$R"
adb install -r "$APK" | grep -q Success; ok $? "install"
echo '{"v":1,"xp":4321,"name":"Keeper","tutorial":true,"settings":{"server":"http://10.0.2.2:8099","quality":0}}' > "$OUT/save.json"; adb push "$OUT/save.json" /data/local/tmp/save.json >/dev/null; adb shell chmod 644 /data/local/tmp/save.json
adb shell run-as $P mkdir -p files; adb shell run-as $P cp /data/local/tmp/save.json files/save.json; ok $? "test save in place"
T0=$(adb shell dumpsys package $P | grep -m1 lastUpdateTime | tr -d '\r'); adb logcat -c; adb shell am start -W -n $A >/dev/null
log "sm: update offered 9.9.9" 90; ok $? "the new version is offered in the game"; sleep 5; shot 1-offer
adb shell input tap 995 534; log "sm: update checked 9.9.9" 60; ok $? "OK downloads and checks the file"
log "sm: installer opened" 5; sleep 6; shot 2-android-asks
adb shell dumpsys window | grep -E "mCurrentFocus|mFocusedApp" | tee -a "$R" | grep -qiE "packageinstaller|settings|android/"; ok $? "Android asks, no browser"
tapon "Settings"; ok $? "Android asks for permission the first time"; sleep 4; tapon "Allow from this source"; sleep 2; shot 3-allow; adb shell input keyevent KEYCODE_BACK; sleep 5
on() { adb shell dumpsys window | grep mCurrentFocus | grep -q "$1"; }
if on packageinstaller; then echo "      the installer went on by itself" | tee -a "$R"
elif on "$P"; then shot 3b-back-in-game; adb shell input tap 995 562; ok $? "back in the game, Install is one tap"; sleep 6
else # Android closed the game
  adb logcat -c; adb shell am start -W -n $A >/dev/null; log "sm: update offered 9.9.9" 60; sleep 5; adb shell input tap 995 534
  log "sm: update was already downloaded" 15; ok $? "Android closed the game; after reopening nothing is downloaded again"; sleep 6
fi; shot 4-confirm
tapon "Update|Install"; ok $? "Android's update button"
for _ in $(seq 40); do T1=$(adb shell dumpsys package $P | grep -m1 lastUpdateTime | tr -d '\r'); [ "$T0" != "$T1" ] && break; sleep 2; done; [ "$T0" != "$T1" ]; ok $? "Android installed the new version"; shot 5-installed
adb shell am force-stop $P; adb logcat -c; adb shell am start -W -n $A >/dev/null; log "sm: menu ready" 60; ok $? "the new version starts"; sleep 3; shot 6-new-version
adb shell run-as $P cat files/save.json | grep -q Keeper; ok $? "progress is kept"
adb logcat -d > "$OUT/log.txt"; ! grep -E "FATAL EXCEPTION.*$P|SCRIPT ERROR" "$OUT/log.txt"; ok $? "no errors in the log"
exit $FAIL
