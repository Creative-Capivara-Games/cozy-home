"""Original deterministic Cozy Home UI SFX. Python 3 + NumPy + SciPy."""
from pathlib import Path
import numpy as np
from scipy.io import wavfile
SR=44100
OUT=Path(__file__).resolve().parent

def note(midi, duration, kind='wood'):
    t=np.arange(round(duration*SR))/SR; f=440*2**((midi-69)/12); p=2*np.pi*f*t
    if kind=='wood': y=np.sin(p)+.24*np.sin(2*p)+.10*np.sin(3*p); decay=16
    elif kind=='bell': y=np.sin(p)+.20*np.sin(2*p)+.07*np.sin(3*p); decay=5
    else: y=np.sin(p)+.12*np.sin(2*p); decay=9
    env=np.minimum(t/.009,1)*np.exp(-t*decay)*np.minimum((duration-t)/.035,1).clip(0,1)
    return y*env

def effect(events,duration,peak):
    out=np.zeros(round(duration*SR))
    for at,midi,d,kind,g in events:
        n=note(midi,d,kind)*g; a=round(at*SR); n=n[:len(out)-a];out[a:a+len(n)]+=n
    return np.round(out/max(np.max(np.abs(out)),1e-9)*peak*32767).astype(np.int16)
SPECS={
'01_select': ([(0,79,.10,'wood',1)],.13,.20),
'02_pickup': ([(0,67,.13,'soft',1),(.055,74,.17,'wood',.7)],.25,.25),
'03_place': ([(0,60,.13,'wood',1),(.025,72,.11,'wood',.23)],.17,.27),
'04_invalid': ([(0,64,.12,'soft',1),(.09,62,.16,'soft',.65)],.28,.16),
'05_puzzle_snap': ([(0,76,.18,'wood',1),(.035,84,.17,'bell',.45)],.25,.25),
'06_activity_complete': ([(0,72,.35,'bell',.8),(.12,76,.32,'bell',.8),(.24,79,.40,'bell',.8),(.37,84,.48,'bell',1)],.93,.32),
'07_keepsake_reward': ([(0,72,.45,'bell',.65),(.13,76,.48,'bell',.7),(.25,79,.55,'bell',.75),(.39,83,.58,'bell',.55),(.52,84,.78,'bell',.8)],1.35,.34)
}
if __name__=='__main__':
    for name,(events,dur,peak) in SPECS.items():
        a=effect(events,dur,peak);assert np.array_equal(a,effect(events,dur,peak));assert a[0]==0 and abs(int(a[-1]))<=8;wavfile.write(OUT/(name+'.wav'),SR,a);print(name,len(a)/SR,int(np.max(np.abs(a.astype(int)))))
