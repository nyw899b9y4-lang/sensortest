# Erzeugt künstliche Fingerkurven (Sinus, Extraschläge, VHF) im App-CSV-Format zum Testen von rhythm.py.
# Aufruf: python3 synthetisch.py sinus|pac|af <fps> [seed] > datei.csv
import numpy as np,sys
rng=np.random.default_rng(int(sys.argv[3]) if len(sys.argv)>3 else 0)
kind=sys.argv[1]; fs=float(sys.argv[2]); T=70
rr=[]; t=0
while t<T:
  if kind=='sinus': r=1.0+0.04*np.sin(2*np.pi*t/4)+rng.normal(0,0.015)
  elif kind=='pac': r=1.0+0.03*np.sin(2*np.pi*t/4)+rng.normal(0,0.015)
  elif kind=='af': r=rng.uniform(0.45,1.1)
  rr.append(r); t+=r
if kind=='pac':
  for i in range(8,len(rr)-1,12): rr[i]*=0.68; rr[i+1]*=1.3
bt=np.cumsum(rr)
def wave(ph):  # ph 0..1 within beat: fast rise, slow decay + dicrotic
  return np.where(ph<0.15, np.sin(np.pi/2*ph/0.15), np.exp(-(ph-0.15)*3.5)+0.15*np.exp(-((ph-0.45)/0.06)**2))
tt=np.arange(0,T,1/fs); x=np.zeros_like(tt)
for i in range(len(bt)-1):
  m=(tt>=bt[i])&(tt<bt[i+1]); ph=(tt[m]-bt[i])/(bt[i+1]-bt[i])*min(1,(bt[i+1]-bt[i])/0.9)
  x[m]=wave(ph)
red=193*(1-0.002*x)+rng.normal(0,0.03,len(tt))+0.5*np.sin(2*np.pi*tt/30)
ep=1.797e12+tt*1000
print('kanal,zeit_ms_epoch,rohsignal,gefiltert,bpm_schaetzung,kontakt,rot,gruen,blau')
for a,b in zip(ep,red): print(f'finger,{a:.0f},0,0,,1.0,{b:.3f},0.7,0.0')
