#!/usr/bin/env bash
# Repairs two bugs in Godot 4.5's Android layer and writes repaired export templates to build/templates.
#
# Bug 1 (black picture after returning to the game, most often on Android 14):
# when Android closes the old drawing surface late, eglSwapBuffers fails with EGL_BAD_SURFACE while the new surface is
# already there. GLSurfaceView then marks the surface as bad and waits for a "surface destroyed" message that has already
# been handled, so it never draws again. The repair: drop the broken EGL surface, wait 50 ms and make a new one.
# Bug 2 (the game closes): when a setting changes that the activity does not handle itself (font size, SIM, theme overlay),
# Android makes a new activity, and Godot then quits the whole game. The repair: the activity handles those changes too.
# Android 11 and older make a new activity for a theme overlay anyway; then the game starts again by itself instead of quitting.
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
    f="$W/s/org/godotengine/godot/gl/GLSurfaceView\$GLThread.smali"; g="$W/s/org/godotengine/godot/GodotActivity.smali"; found=0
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
      found=1
    fi
    if [ -f "$g" ]; then
      python3 - "$g" <<'PY'
import re,sys
p=sys.argv[1]; s=open(p).read(); A='Lorg/godotengine/godot/GodotActivity;'
Q='Lorg/godotengine/godot/utils/ProcessPhoenix;->forceQuit(Landroid/app/Activity;)V'
assert s.count(Q)==1,s.count(Q); s=s.replace(Q,A+'->quitOrStartAgain(Landroid/app/Activity;)V')
s,n=re.subn(r'(\.method protected onDestroy\(\)V\n    \.registers \d+\n)',lambda m:m[1]+f'    invoke-static/range {{p0 .. p0}}, {A}->noteRelaunch(Landroid/app/Activity;)V\n',s); assert n==1,n
s+=f'''
.field private static relaunched:Z

.method private static noteRelaunch(Landroid/app/Activity;)V
    .registers 2
    invoke-virtual {{p0}}, Landroid/app/Activity;->isChangingConfigurations()Z
    move-result v0
    if-eqz v0, :no
    sput-boolean v0, {A}->relaunched:Z
    :no
    return-void
.end method

.method private static quitOrStartAgain(Landroid/app/Activity;)V
    .registers 3
    sget-boolean v0, {A}->relaunched:Z
    if-eqz v0, :quit
    const-string v0, "GodotActivity"
    const-string v1, "Starting again after a relaunch"
    invoke-static {{v0, v1}}, Landroid/util/Log;->v(Ljava/lang/String;Ljava/lang/String;)I
    invoke-static {{p0}}, Lorg/godotengine/godot/utils/ProcessPhoenix;->triggerRebirth(Landroid/content/Context;)V
    return-void
    :quit
    invoke-static {{p0}}, {Q}
    return-void
.end method
'''
open(p,'w').write(s)
PY
      found=$((found+1))
    fi
    if [ $found -gt 0 ]; then
      java -jar "$D/smali.jar" a -a 24 -o "$W/$dex" "$W/s" 2>/dev/null; (cd "$W"; zip -q t.apk "$dex"); hit=$((hit+found))
    fi; rm -rf "$W/s"
  done
  [ $hit = 2 ] || { echo "GLSurfaceView or GodotActivity not found in the $v template"; exit 1; }
  (cd "$W"; unzip -qo t.apk AndroidManifest.xml; python3 - AndroidManifest.xml <<'PY'
import struct,sys
b=bytearray(open(sys.argv[1],'rb').read()); pos=8; ids=[]; n=0
while pos<len(b):
    t,h,size=struct.unpack_from('<HHI',b,pos)
    if t==0x0180: ids=struct.unpack_from('<%dI'%((size-h)//4),b,pos+h)
    if t==0x0102:
        start,asize,count=struct.unpack_from('<HHH',b,pos+h+8)
        for i in range(count):
            a=pos+h+start+i*asize; name=struct.unpack_from('<I',b,a+4)[0]
            if name<len(ids) and ids[name]==0x0101001f:      # android:configChanges
                old=struct.unpack_from('<I',b,a+16)[0]
                # + mcc, mnc, touchscreen, colorMode, grammaticalGender, fontWeightAdjustment, fontScale, assetsPaths
                struct.pack_into('<I',b,a+16,old|0xD000C00B); n+=1; print('configChanges 0x%08x -> 0x%08x'%(old,old|0xD000C00B))
    pos+=size
assert n==1,n
open(sys.argv[1],'wb').write(b)
PY
  zip -q t.apk AndroidManifest.xml)
  zip -qd "$W/t.apk" 'META-INF/*.SF' 'META-INF/*.RSA' 'META-INF/MANIFEST.MF' >/dev/null 2>&1 || true
  cp "$W/t.apk" "$OUT/android_$v.apk"; rm -r "${W:?}"; echo "patched $v"
done
