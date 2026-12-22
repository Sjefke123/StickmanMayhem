#!/usr/bin/env python3
"""Tests the update inside the game for real with the Linux version: Skip, OK, download, check, replace, restart, damaged file.
Needs xvfb and xdotool. Usage: tests/update_test.py [folder for screenshots]"""
import hashlib,http.server,json,os,shutil,subprocess,sys,tempfile,threading,time
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); zipf=R+'/build/linux/StickmanMayhem-linux.zip'; blob=open(zipf,'rb').read(); real=hashlib.sha256(blob).hexdigest()
W=tempfile.mkdtemp(); exe=W+'/StickmanMayhem.x86_64'; shots=sys.argv[1] if len(sys.argv)>1 else None; state={'sha':real,'hits':0}; bad=0
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self,*a): pass
    def do_GET(self):
        if self.path.startswith('/api/v1/release/latest'): b=json.dumps({'release':{'platform':'linux','version':'9.9.9','version_code':999,'changelog':'## New\n- Test notes','size':len(blob),'sha256':state['sha'],'url':'/dl/new.zip'}}).encode()
        elif self.path=='/dl/new.zip': b=blob; state['hits']+=1
        else: b=b'{}'
        self.send_response(200); self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b)
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),H); threading.Thread(target=srv.serve_forever,daemon=True).start()
D=W+'/data'; sd=D+'/godot/app_userdata/Stickman Mayhem'; os.makedirs(sd); env={**os.environ,'XDG_DATA_HOME':D}
def ok(c,m):
    global bad; print(('ok   ' if c else 'FAIL ')+m,flush=True); bad+=not c
def save(**k): json.dump({'v':1,'xp':1234,'name':'Keeper','tutorial':True,'settings':{'server':'http://127.0.0.1:%d'%srv.server_port,'lang':'nl'},**k},open(sd+'/save.json','w'))
def install(): subprocess.run(['unzip','-qo',zipf,'-d',W],check=True)
disp=':%d'%(200+os.getpid()%300); X=subprocess.Popen(['Xvfb',disp,'-screen','0','1280x720x24'],stderr=subprocess.DEVNULL); env['DISPLAY']=disp; time.sleep(1.5)
def run():
    global log; log=open(W+'/log','wb'); return subprocess.Popen(['stdbuf','-oL',exe,'--audio-driver','Dummy','--rendering-driver','opengl3','--resolution','1280x720'],env=env,stdout=log,stderr=log,start_new_session=True)
def text(): return open(W+'/log','rb').read().decode('utf8','replace')
def until(f,s):
    t=time.time()
    while time.time()-t<s:
        if f(): return True
        time.sleep(.2)
    return False
def key(*k): subprocess.run(['xdotool','key','--delay','120',*k],env=env)
def pic(n):
    if shots: subprocess.run(['import','-window','root',f'{shots}/{n}.png'],env=env)
def saved(): 
    try: return json.load(open(sd+'/save.json'))
    except Exception: return {}
try:
    print('save file:',[l for l in open(R+'/game/autoload/save.gd') if 'const PATH' in l][0].strip())
    install(); save(); p=run(); ok(until(lambda:'update offered 9.9.9' in text(),40),'the new version is offered on the menu'); time.sleep(1.5); pic('update-offer')
    key('Return'); ok(until(lambda:saved().get('skip_update')==999,8),'Skip is remembered'); ok(state['hits']==0,'Skip downloads nothing'); p.kill(); p.wait()
    p=run(); ok(until(lambda:'menu ready' in text(),40) and not until(lambda:'update offered' in text(),5),'a skipped version is not offered again'); p.kill(); p.wait()
    save(); state['sha']='0'*64; before=hashlib.sha256(open(exe,'rb').read()).hexdigest(); p=run(); until(lambda:'update offered' in text(),40); time.sleep(1.5); key('Right','Return')
    ok(until(lambda:'update failed' in text(),40),'a file that does not match is refused'); time.sleep(.5); pic('update-refused'); ok(hashlib.sha256(open(exe,'rb').read()).hexdigest()==before and not os.listdir(sd+'/update'),'and the game itself is untouched'); p.kill(); p.wait()
    save(); state['sha']=real; ino=os.stat(exe).st_ino; p=run(); until(lambda:'update offered' in text(),40); time.sleep(1.5); key('Right','Return')
    ok(until(lambda:'restarting into the new version' in text(),60),'OK downloads, checks and restarts'); ok(until(lambda:os.stat(exe).st_ino!=ino,10),'the program was replaced')
    ok(p.wait(20)==0,'the old version closes'); ok(until(lambda:not os.path.exists(exe+'.old') ,40),'the new version runs and cleans up'); s=saved(); ok(s.get('xp')==1234 and s.get('name')=='Keeper','progress is kept')
    ok(subprocess.run(['pgrep','-f',exe],capture_output=True).returncode==0,'the new version is running')
finally: subprocess.run(['pkill','-f',exe]); X.terminate(); srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
sys.exit(bad>0)
