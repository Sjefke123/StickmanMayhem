#!/usr/bin/env python3
"""Synthesises every sound effect and music track of Stickman Mayhem. No samples are used.
Usage: python3 tools/make_audio.py   (needs numpy and ffmpeg)"""
import numpy as np, wave, subprocess, os, sys
R=44100; root=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','game','audio')
rng=np.random.default_rng(5)
def T(d): return np.arange(int(R*d))/R
def env(t,a,d): return np.minimum(1,t/max(a,1e-4))*np.exp(-t/d)
def noise(n): return rng.uniform(-1,1,n)
def lp(x,f):
    f=np.broadcast_to(np.asarray(f,float),x.shape); k=1-np.exp(-2*np.pi*f/R); y=np.empty_like(x); s=0.
    for i in range(len(x)): s+=k[i]*(x[i]-s); y[i]=s
    return y
def sweep(t,f0,f1,c): return np.sin(2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t/c))/R)
def save(name,x,vol=.8,sub='sfx'):
    x=np.asarray(x); x=np.tanh(x/np.max(np.abs(x))*1.3); x=x/np.max(np.abs(x))*vol
    n=min(300,len(x[...,0]) if x.ndim>1 else len(x)); 
    if sub=='sfx': x[-n:]*=np.linspace(1,0,n)
    d=os.path.join(root,sub); os.makedirs(d,exist_ok=True); w=f'/tmp/_{name}.wav'
    with wave.open(w,'wb') as f:
        f.setnchannels(x.ndim); f.setsampwidth(2); f.setframerate(R); f.writeframes((x*32767).astype('<i2').tobytes())
    if sub=='sfx': os.replace(w,f'{d}/{name}.wav') if os.stat('/tmp').st_dev==os.stat(d).st_dev else (subprocess.run(['cp',w,f'{d}/{name}.wav'],check=True),os.remove(w))
    else: subprocess.run(['ffmpeg','-y','-loglevel','error','-i',w,'-c:a','libvorbis','-q:a','4',f'{d}/{name}.ogg'],check=True); os.remove(w)
def sfx():
    t=T(.22); save('hit',sweep(t,240,70,.03)*env(t,.001,.06)+.7*lp(noise(len(t)),3000)*env(t,.001,.03))
    t=T(.4); save('hit_heavy',1.2*sweep(t,200,42,.05)*env(t,.001,.13)+lp(noise(len(t)),1800)*env(t,.001,.05))
    t=T(.2); save('swing',lp(noise(len(t)),600+3800*np.sin(np.pi*t/.2))*np.sin(np.pi*t/.2)**2,.35)
    t=T(.32); save('swing_heavy',lp(noise(len(t)),300+2200*np.sin(np.pi*t/.32))*np.sin(np.pi*t/.32)**2,.45)
    t=T(.35); save('block',sum(np.sin(2*np.pi*f*t) for f in(820,1370,2210))*env(t,.001,.06)+.5*noise(len(t))*env(t,.001,.01),.5)
    t=T(.7); save('parry',sum(np.sin(2*np.pi*f*t)*env(t,.001,.2/(i+1)) for i,f in enumerate((1320,1980,2970,4400))),.55)
    t=T(.18); save('jump',sweep(t,240,620,-.12 if 0 else .06)*env(t,.004,.06),.3)
    t=T(.15); save('land',sweep(t,130,50,.03)*env(t,.001,.04)+.3*lp(noise(len(t)),900)*env(t,.001,.03),.4)
    t=T(1.1); save('boom',1.3*sweep(t,120,28,.12)*env(t,.001,.35)+lp(noise(len(t)),200+4500*np.exp(-t/.09))*env(t,.001,.3),.95)
    t=T(.9); save('ko',sweep(t,520,55,.16)*env(t,.002,.3)+.7*lp(noise(len(t)),1200)*env(t,.001,.12),.9)
    t=T(.2); save('shoot',np.sign(sweep(t,1500,260,.05))*env(t,.001,.05),.32)
    t=T(.22); save('bow',np.sin(2*np.pi*190*t)*env(t,.001,.05)+.5*lp(noise(len(t)),4000)*env(t,.02,.03),.45)
    t=T(.4); save('cannon',sweep(t,170,45,.05)*env(t,.001,.12)+lp(noise(len(t)),2500)*env(t,.001,.06),.7)
    t=T(.14); save('flame',lp(noise(len(t)),1400)*np.sin(np.pi*t/.14),.25)
    t=T(.3); save('ice',sum(np.sin(2*np.pi*f*t)*env(np.maximum(t-i*.03,0),.001,.05)*(t>i*.03) for i,f in enumerate((2100,2800,3500,4200))),.35)
    t=T(.35); save('zap',np.sign(np.sin(2*np.pi*(90+60*noise(len(t)))*t))*env(t,.001,.1)*.6+noise(len(t))*env(t,.001,.05),.4)
    t=T(.8); save('vortex',np.sin(2*np.pi*np.cumsum(70+40*np.sin(2*np.pi*9*t))/R)*np.sin(np.pi*t/.8),.5)
    t=T(.8); save('shockwave',sweep(t,300,35,.09)*env(t,.001,.25)+.6*lp(noise(len(t)),900)*env(t,.01,.2),.85)
    t=T(.4); save('pickup',np.sin(2*np.pi*np.where(t<.09,660,np.where(t<.18,880,1320))*t)*env(t,.002,.16),.4)
    t=T(.3); save('coin',np.sin(2*np.pi*np.where(t<.06,1318,1760)*t)*env(t,.001,.1),.35)
    t=T(.06); save('click',np.sin(2*np.pi*720*t)*env(t,.001,.015),.35)
    t=T(.12); save('back',np.sin(2*np.pi*(520-1800*t)*t)*env(t,.001,.04),.3)
    t=T(.16); save('count',np.sign(np.sin(2*np.pi*440*t))*env(t,.002,.06),.25)
    t=T(.6); save('fight',sum(np.sign(np.sin(2*np.pi*f*t)) for f in(440,554,659))*env(t,.002,.22),.4)
    t=T(.5); save('break',lp(noise(len(t)),2600)*env(t,.001,.07)+sum(np.sin(2*np.pi*f*t)*env(t,.001,.03) for f in(310,470,730)),.55)
    t=T(.6); save('heal',sum(np.sin(2*np.pi*f*t)*env(np.maximum(t-i*.08,0),.01,.15)*(t>i*.08) for i,f in enumerate((523,659,784,1046))),.4)
    t=T(.9); save('roar',np.tanh(3*np.sin(2*np.pi*np.cumsum(85+30*np.exp(-t/.3)+14*np.sin(2*np.pi*27*t))/R))*np.sin(np.pi*np.minimum(1,t/.9))**.6+.4*lp(noise(len(t)),700)*env(t,.05,.3),.7)
    t=T(.25); save('bounce',sweep(t,180,520,.08)*env(t,.002,.08),.4)
    t=T(.16); save('punch',sweep(t,330,95,.02)*env(t,.001,.035)+.9*lp(noise(len(t)),4200)*env(t,.001,.016))
    t=T(.26); save('kick',1.1*sweep(t,210,52,.04)*env(t,.001,.08)+.5*lp(noise(len(t)),1500)*env(t,.001,.04))
    t=T(.2); save('grab',lp(noise(len(t)),1500)*env(t,.012,.04)+.5*sweep(t,150,240,.05)*env(t,.004,.05),.55)
    t=T(.38); save('throw',lp(noise(len(t)),500+3000*(t/.38))*np.sin(np.pi*t/.38)**1.6+.25*sweep(t,170,420,.15)*np.sin(np.pi*t/.38),.5)
    t=T(.42); save('bodyfall',sweep(t,130,38,.05)*env(t,.001,.09)+.55*lp(noise(len(t)),700)*env(t,.002,.07)+.5*sweep(np.maximum(t-.12,0),110,40,.04)*env(np.maximum(t-.12,0),.001,.06)*(t>.12),.8)
    t=T(1.4); save('win',sum(sum(np.sign(np.sin(2*np.pi*f*m*t))*.5 for m in(1,1.005))*env(np.maximum(t-i*.13,0),.004,.3)*(t>i*.13) for i,f in enumerate((523,659,784,1046))),.4)
    t=T(1.1); save('lose',sum(np.sign(np.sin(2*np.pi*f*t))*env(np.maximum(t-i*.2,0),.004,.2)*(t>i*.2) for i,f in enumerate((392,330,262))),.32)
    t=T(.9); save('levelup',sum(np.sin(2*np.pi*f*t)*env(np.maximum(t-i*.07,0),.004,.25)*(t>i*.07) for i,f in enumerate((659,784,988,1318,1568))),.4)
def hz(n): return 440*2**((n-69)/12)
def add(buf,i,x,g,pan=0.):
    i=int(i)%len(buf)
    L=len(buf); idx=(np.arange(len(x))+i)%L
    buf[idx,0]+=x*g*(1-max(pan,0)); buf[idx,1]+=x*g*(1+min(pan,0))
def saw(f,t): return sum(np.sin(2*np.pi*f*k*t)/k for k in range(1,9) if f*k<R/2)
def track(name,bpm,root_n,prog,bars,drums,lead,bassp,seed,scale=(0,3,5,7,10,12,15,17)):
    r=np.random.default_rng(seed); b=60/bpm; n=int(bars*4*b*R); buf=np.zeros((n,2))
    kt=T(.28); kick=sweep(kt,150,45,.035)*env(kt,.001,.11); st=T(.2); sn=noise(len(st))*env(st,.001,.055)+np.sin(2*np.pi*190*st)*env(st,.001,.05)
    ht=T(.05); hh=noise(len(ht))*env(ht,.001,.013); hh[1:]-=hh[:-1]*.9
    mot=[r.integers(0,len(scale)) if r.random()<.62 else -1 for _ in range(32)]
    for bar in range(bars):
        ch=prog[bar%len(prog)]; o=bar*4*b*R
        if drums and bar>=(0 if drums>1 else 2):
            for q in range(4):
                if drums>1 or q%2==0: add(buf,o+q*b*R,kick,.95)
                if q%2: add(buf,o+q*b*R,sn,.42)
            if drums>1 and bar%2: add(buf,o+2.5*b*R,kick,.7)
            for q in range(8): add(buf,o+q*.5*b*R,hh,.3 if q%2 else .17,.3)
        for q,on in enumerate(bassp):
            if on:
                t=T(b*.46); f=hz(root_n+ch+(12 if on==2 else 0)); add(buf,o+q*.5*b*R,np.tanh(1.6*saw(f,t))*env(t,.004,.17),.36)
        t=T(4*b)
        for iv in((0,7,12) if ch in(0,5) else (0,7,16)):
            p=sum(np.sin(2*np.pi*hz(root_n+24+ch+iv)*d*t)+.35*np.sin(4*np.pi*hz(root_n+24+ch+iv)*d*t) for d in(.997,1.004))
            add(buf,o,p*np.minimum(1,t/.25)*np.minimum(1,(4*b-t)/.3),.042,(iv-7)/18)
        if lead and bar%8>=(2 if bar<8 else 0):
            for q in range(16):
                m=mot[(q+16*(bar%2))%32]
                if m>=0:
                    t=T(b*.34); f=hz(root_n+36+scale[m]+(ch if bar%4==3 else 0)); w=np.sign(np.sin(2*np.pi*f*t))*.5+np.sin(2*np.pi*f*t)
                    x=w*env(t,.004,.09)
                    add(buf,o+q*.25*b*R,x,.085*lead,.25 if q%2 else -.25); add(buf,o+(q*.25+.75)*b*R,x,.03*lead,-.6 if q%2 else .6)
    save(name,buf,.7,'music')
def music():
    track('menu',104,33,(0,0,-4,-2),16,1,.8,(1,0,0,1,0,0,2,0),11)
    track('battle1',148,33,(0,0,3,-2),16,2,1,(1,1,2,1,1,2,1,2),21)
    track('battle2',138,30,(0,5,-4,3),16,2,1,(1,0,1,2,1,0,2,1),34)
    track('battle3',156,35,(0,-2,-4,-5),16,2,.9,(1,2,1,2,1,2,1,2),47)
    track('victory',126,36,(0,5,7,0),8,2,1.2,(1,0,1,1,2,0,1,2),72,(0,4,7,9,12,14,16,19))
    track('defeat',72,33,(0,-4,-2,-5),4,0,.7,(1,0,0,0,1,0,0,0),83)
    track('boss',164,28,(0,1,0,-2),16,2,1.1,(1,1,1,1,2,1,1,2),58,(0,1,3,6,7,10,12,13))
if __name__=='__main__': sfx(); music(); print('audio done')
