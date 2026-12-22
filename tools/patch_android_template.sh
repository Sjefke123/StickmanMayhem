#!/usr/bin/env bash
# Repairs a bug in Godot 4.5's Android layer and writes repaired export templates to build/templates.
#
# The bug (black picture after returning to the game, most often on Android 14):
# when Android closes the old drawing surface late, eglSwapBuffers fails with EGL_BAD_SURFACE while the new surface is
# already there. GLSurfaceView then marks the surface as bad and waits for a "surface destroyed" message that has already
# been handled, so it never draws again. The repair: drop the broken EGL surface, wait 50 ms and make a new one.
# Godot aligns and signs the result itself during export. Needs Java, zip, curl or $SMALI_DIR with smali.jar and baksmali.jar 2.5.2.
set -euo pipefail
cd "$(dirname "$0")/.."; OUT=$PWD/build/templates; T="${GODOT_TEMPLATES:-$(ls -d "$HOME"/.local/share/godot/export_templates/4.5.1* | head -1)}"
[ -s "$OUT/android_release.apk" ] && [ -s "$OUT/android_debug.apk" ] && [ "$OUT/android_debug.apk" -nt "$0" ] && exit 0
D="${SMALI_DIR:-$HOME/.cache/stickman-smali}"; mkdir -p "$OUT" "$D"
for j in smali baksmali; do [ -s "$D/$j.jar" ] || curl -fsSL -m 120 -o "$D/$j.jar" "https://bitbucket.org/JesusFreke/smali/downloads/$j-2.5.2.jar"; done
for v in release debug; do
  W=$(mktemp -d); cp "$T/android_$v.apk" "$W/t.apk"; hit=0
  for dex in $(unzip -Z1 "$W/t.apk" 'classes*.dex'); do
    unzip -qo "$W/t.apk" "$dex" -d "$W"; java -jar "$D/baksmali.jar" d -a 24 -o "$W/s" "$W/$dex" 2>/dev/null
    f="$W/s/org/godotengine/godot/gl/GLSurfaceView\$GLThread.smali"
    if [ -f "$f" ]; then
      python3 - "$f" <<'PY'
import re,sys
p=sys.argv[1]; s=open(p).read(); C='Lorg/godotengine/godot/gl/GLSurfaceView$GLThread;'
a=s.index('.method private guardedRun()V'); b=s.index('.end method',a); g=s[a:b]
puts=list(re.finditer(r'iput-boolean (\w+), (\w+), '+re.escape(C)+r'->mSurfaceIsBad:Z',g))
assert len(puts)==3,('expected 3 writes, found',len(puts))
# the first write clears the flag, the other two are the failed createSurface and the failed swap
for m in reversed(puts[1:]) if g.find('mWaitingForSurface:Z')<puts[1].start() else []:
    g=g[:m.start()]+f'invoke-direct/range {{{m.group(2)} .. {m.group(2)}}}, {C}->retrySurfaceLocked()V'+g[m.end():]
assert g.count('retrySurfaceLocked')==2
s=s[:a]+g+s[b:]
s+=f'''
.method private retrySurfaceLocked()V
    .registers 4
    invoke-direct {{p0}}, {C}->stopEglSurfaceLocked()V
    invoke-static {{}}, Lorg/godotengine/godot/gl/GLSurfaceView;->-$$Nest$sfgetsGLThreadManager()Lorg/godotengine/godot/gl/GLSurfaceView$GLThreadManager;
    move-result-object v0
    const-wide/16 v1, 0x32
    invoke-virtual {{v0, v1, v2}}, Ljava/lang/Object;->wait(J)V
    return-void
.end method
'''
open(p,'w').write(s)
PY
      java -jar "$D/smali.jar" a -a 24 -o "$W/$dex" "$W/s" 2>/dev/null; (cd "$W"; zip -q t.apk "$dex"); hit=1
    fi; rm -rf "$W/s"
  done
  [ $hit = 1 ] || { echo "GLSurfaceView not found in the $v template"; exit 1; }
  zip -qd "$W/t.apk" 'META-INF/*.SF' 'META-INF/*.RSA' 'META-INF/MANIFEST.MF' >/dev/null 2>&1 || true
  cp "$W/t.apk" "$OUT/android_$v.apk"; rm -r "${W:?}"; echo "patched $v"
done
