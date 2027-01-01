# SPDX-License-Identifier: AGPL-3.0-or-later
"""Compone la música del tráiler solo con síntesis: piano, cuerdas, bajo y tambores, sin muestras de nadie.
Uso: python musica_trailer.py salida.wav golpe corte final   (segundos)"""
import numpy as np, sys
from scipy import signal
from scipy.io import wavfile
SR=44100; BPM=90; B=60/BPM; rng=np.random.default_rng(7)
T=63.0; N=int(T*SR); L=np.zeros(N); R=np.zeros(N); envio=np.zeros(N)
hz=lambda m:440*2**((m-69)/12)
def pon(x,t,g=1,pan=0,rev=.2):
    i=int(t*SR); x=x[:max(0,N-i)]; 
    L[i:i+len(x)]+=x*g*np.cos((pan+1)*np.pi/4)*1.2; R[i:i+len(x)]+=x*g*np.sin((pan+1)*np.pi/4)*1.2; envio[i:i+len(x)]+=x*g*rev
tt=lambda d:np.arange(int(d*SR))/SR
def bp(x,a,b,o=2): return signal.sosfilt(signal.butter(o,[a,b],'band',fs=SR,output='sos'),x)
def lp(x,f,o=2): return signal.sosfilt(signal.butter(o,f,'low',fs=SR,output='sos'),x)
def hp(x,f,o=2): return signal.sosfilt(signal.butter(o,f,'high',fs=SR,output='sos'),x)
def piano(m,d=4.5,v=1):
    t=tt(d); f=hz(m); x=0
    for h in range(1,9):
        fh=f*h*np.sqrt(1+.0004*h*h)
        x=x+np.sin(2*np.pi*fh*t+h)*np.exp(-t*(.7+.55*h))/h**(1.5-.3*v)
    golpe=lp(rng.standard_normal(len(t)),900)*np.exp(-t*60)*.25
    return (x+golpe)*np.minimum(t/.006,1)*.35*v
def sierra(m,d,det=.08,voces=5):
    t=tt(d); x=0
    for k in range(voces):
        f=hz(m+det*(k-(voces-1)/2)); x=x+signal.sawtooth(2*np.pi*f*t+rng.random()*6.28)
    return x/voces
def env(x,a,r):
    n=len(x); e=np.minimum(np.arange(n)/max(1,a*SR),1)*np.minimum((n-np.arange(n))/max(1,r*SR),1); return x*e
def taiko(v=1,f0=62):
    t=tt(1.5); f=f0*(1+1.3*np.exp(-t*32)); x=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*5)
    return np.tanh((x+bp(rng.standard_normal(len(t)),120,1400)*np.exp(-t*38)*.5)*1.8)*v
def caja(v=1):
    t=tt(.35); return bp(rng.standard_normal(len(t)),900,7000)*np.exp(-t*22)*.5*v
def tic(v=1,alto=True):
    t=tt(.06); return np.sin(2*np.pi*(3100 if alto else 2300)*t)*np.exp(-t*130)*.25*v+hp(rng.standard_normal(len(t)),5000)*np.exp(-t*220)*.12*v
def braam(m,d=4.5):
    t=tt(d); x=sum(sierra(m+q,d,.13,7)*g for q,g in [(-12,1),(0,.9),(7,.35),(12,.35)])
    c=250+2600*np.exp(-t*1.1)*np.minimum(t/.08,1)
    y=np.zeros_like(x); b=2048
    zi=np.zeros((1,2)); 
    for i in range(0,len(x),b):
        s=signal.butter(2,float(c[i]),'low',fs=SR,output='sos'); y[i:i+b],zi=signal.sosfilt(s,x[i:i+b],zi=zi)
    sub=np.sin(2*np.pi*hz(m-12)*t)*np.exp(-t*.8)
    return np.tanh((y*1.6+sub)*1.7)*np.minimum(t/.02,1)*np.exp(-t*.75)
def subida(d):
    t=tt(d); x=rng.standard_normal(len(t)); y=np.zeros_like(x); b=2048; zi=np.zeros((1,2))
    for i in range(0,len(x),b):
        p=i/len(x); s=signal.butter(2,300+7000*p**2,'low',fs=SR,output='sos'); y[i:i+b],zi=signal.sosfilt(s,x[i:i+b],zi=zi)
    f=hz(50)*2**(t/d*1.0); return (y*.35+signal.sawtooth(2*np.pi*np.cumsum(f)/SR)*.10)*(t/d)**2.2
# tiempos del montaje
HIT,CORTE,FIN=[float(a) for a in sys.argv[2:5]]
# --- intro: piano, zumbido y reloj ---
d=HIT; dr=env(lp(sierra(38,d,.06),260)+.7*lp(sierra(45,d,.05),330),4,.4); pon(dr*(.35+.65*tt(d)/d),0,.20,0,.5)
mel=[(0,74),(2,69),(4,77),(6,76),(8,74),(10,70),(12,69),(14,65),(16,74),(18,69),(20,79),(22,77),(24,76),(25,73)]
ini=HIT-26*B
for b,m in mel:
    if ini+b*B>=0: pon(piano(m,4.5,.8),ini+b*B,.42,.15*np.sin(b),.7)
for b,a in [(0,(50,57)),(4,(46,53)),(8,(43,50)),(12,(45,52)),(16,(50,57)),(20,(43,50)),(24,(45,49))]:
    for m in a:
        if ini+b*B>=0: pon(piano(m,5,.6),ini+b*B,.34,-.2,.6)
k=0; t=ini%B
while t<HIT-.3: pon(tic(.5+.5*t/HIT,k%2==0),t,.8,.35 if k%2 else -.35,.25); t+=B; k+=1
pon(subida(4*B),HIT-4*B,.55,0,.3)
# --- golpe y carrera ---
pon(braam(38,4.5),HIT,.62,0,.4); pon(taiko(1.2,48),HIT,.8,0,.5)
prog=[38,38,34,36, 38,38,41,37]; esc={38:(62,65,69),34:(58,62,65),36:(60,64,67),41:(60,65,69),37:(61,64,69)}
t0=HIT; bar=0
while t0<CORTE-.05:
    r=prog[bar%8]; fz=min(1,.55+.45*(t0-HIT)/(CORTE-HIT)); 
    for s in range(16):
        t=t0+s*B/4
        if t>=CORTE-.02: break
        n=r+(12 if s%8 in(3,6) else 0)
        x=env(np.tanh(lp(sierra(n,B/4*.95,.05,3),300+1500*fz*(1 if s%4==0 else .55))*3),.004,.03); pon(x,t,.27,0,.05)
        m=esc[r][[0,1,2,1][s%4]]+(12 if bar>=4 else 0)
        x=env(bp(sierra(m,B/4*.7,.10,5),300,5200),.008,.05); pon(x,t,.30*fz*(1.25 if s%4==0 else .8),.45,.35)
        if bar>=2: pon(env(bp(sierra(m-12,B/4*.7,.10,5),200,3500),.008,.05),t,.22*fz,-.45,.3)
        if s in (0,3,6,8,11,14): pon(taiko(1.0 if s in(0,8) else .6,60 if s in(0,8) else 84),t,.55,[0,-.3,.3,0,-.3,.3][(0,3,6,8,11,14).index(s)],.25)
        if s%4==2 and bar>=2: pon(caja(.5*fz),t,.5,.1,.2)
        if s in(4,12): pon(caja(1.0),t,.55,0,.35)
    if bar%4==0 and bar: pon(braam(r,3),t0,.34,0,.3)
    for m in esc[r]: pon(env(lp(sierra(m,4*B,.09,7),1200+1800*fz),.25,.2),t0,.085*fz,0,.5)
    t0+=4*B; bar+=1
pon(subida(8*B)[:int(8*B*SR)],CORTE-8*B,.6,0,.3)
for q in range(8): pon(taiko(.5+.06*q,80),CORTE-2*B+q*B/4,.55,0,.2)
for a in (L,R,envio): a[int(CORTE*SR):]*=0
# --- silencio y final ---
pon(taiko(1.3,44),CORTE,.5,0,.9)
d=FIN-CORTE; pon(env(lp(sierra(38,d,.05),180),1.5,.3),CORTE,.16,0,.6)
for b,m,v in [(1.2,74,.9),(4.0,69,.7),(7.0,77,.8),(10.0,76,.7),(13.0,73,.8)]:
    if CORTE+b<FIN-.5: pon(piano(m,6,v),CORTE+b,.42,0,1.0); pon(piano(m-24,6,v*.7),CORTE+b,.34,0,.8)
t=CORTE+4*B
while t<FIN-1.2: pon(tic(.7),t,.6,0,.5); t+=2*B
pon(subida(3*B),FIN-3*B,.7,0,.3)
pon(braam(38,7),FIN,.95,0,.6); pon(taiko(1.5,40),FIN,.9,0,.8); pon(piano(50,7,1),FIN,.5,0,.8); pon(piano(74,7,.8),FIN+2*B*1.5,.35,0,1)
# reverberación por convolución con ruido que decae
t=tt(3.2); ir=[lp(rng.standard_normal(len(t))*np.exp(-t*1.9),5200) for _ in 'LR']; ir=[i/np.sqrt((i**2).sum()) for i in ir]
w=hp(envio,140); L+=signal.fftconvolve(w,ir[0])[:N]*.55; R+=signal.fftconvolve(w,ir[1])[:N]*.55
M=np.stack([L,R],1); M=hp(M.T,28).T; M=np.tanh(M/np.percentile(np.abs(M),99.6)*.85); M*=.89/np.abs(M).max()
f=np.ones(N); f[-int(1.5*SR):]=np.linspace(1,0,int(1.5*SR)); M*=f[:,None]
wavfile.write(sys.argv[1],SR,(M*32767).astype(np.int16))
