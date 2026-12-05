"""Original Cozy Home musical direction studies. Offline deterministic synthesis."""
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

SR=44100; BPM=96; BEAT=60/BPM; N=round(32*BEAT*SR)
OUT=Path(__file__).resolve().parent
# Original 8-bar theme; (start in beats, duration, MIDI note). No existing song used.
MELODY=[(0,.75,76),(1,.5,79),(1.5,.5,81),(2,1.5,79),(4,.75,74),(5,.5,77),(5.5,.5,79),(6,1.5,76),(8,.75,72),(9,.5,76),(9.5,.5,79),(10,1.5,81),(12,1,79),(13,.75,76),(14,1.5,74),(16,.75,77),(17,.5,81),(17.5,.5,84),(18,1.5,81),(20,.75,76),(21,.5,79),(21.5,.5,81),(22,1.5,76),(24,.75,74),(25,.5,77),(25.5,.5,81),(26,.75,79),(27,.75,77),(28,1,76),(29,.75,74),(30,1.65,72)]
# Cmaj7, G/B, Am7, Em7, Fmaj7, C/E, Dm7, G7 (resolves to C on repeat).
CHORDS=[(48,[60,64,67,71]),(47,[59,62,67,71]),(45,[57,60,64,67]),(40,[55,59,62,64]),(41,[57,60,64,65]),(40,[55,60,64,67]),(38,[53,57,60,65]),(43,[55,59,62,65])]

def tone(midi,beats,kind):
    sec=beats*BEAT; release={'piano':.29,'guitar':.18,'flute':.11,'chip':.035,'tri':.045,'bass':.12}[kind]; t=np.arange(round((sec+release)*SR))/SR
    f=440*2**((midi-69)/12); w=2*np.pi*f*t
    attack={'piano':.007,'guitar':.006,'flute':.055,'chip':.006,'tri':.008,'bass':.012}[kind]
    env=np.minimum(t/attack,1)*np.clip((sec+release-t)/release,0,1)
    if kind=='chip':
        y=sum(np.sin(k*w)/k for k in (1,3,5,7) if k*f<SR*.45)*.8; env*=.82+.18*np.exp(-t*9)
    elif kind=='tri':
        y=sum((-1)**i*np.sin(k*w)/k**2 for i,k in enumerate((1,3,5,7)) if k*f<SR*.45)
    elif kind=='piano':
        y=sum(a*np.sin(w*k*(1+.00025*k))*np.exp(-t*d) for k,a,d in [(1,1,1.7),(2,.42,3.6),(3,.18,6),(4,.11,8),(5,.055,13)])*.62
    elif kind=='guitar':
        y=sum(a*np.sin(k*w+.14*k)*np.exp(-t*d) for k,a,d in [(1,1,2.8),(2,.42,5),(3,.29,8),(4,.13,11),(5,.07,15),(6,.03,18)])*.61
    elif kind=='flute':
        phase=w+.14*np.sin(2*np.pi*5*t)*np.minimum(t/.25,1); y=.83*np.sin(phase)+.11*np.sin(2*phase)+.06*np.sin(3*phase); env*=.94+.06*np.sin(2*np.pi*4*t)
    else:
        y=.85*np.sin(w)+.17*np.sin(2*w)+.055*np.sin(3*w); env*=.65+.35*np.exp(-t*5)
    return y*env

def mix(buf,y,beat,amp,pan=0):
    idx=(round(beat*BEAT*SR)+np.arange(len(y)))%N
    buf[idx,0]+=y*amp*np.sqrt((1-pan)/2); buf[idx,1]+=y*amp*np.sqrt((1+pan)/2)

def percussion(rng,kind):
    t=np.arange(round(.13*SR))/SR
    if kind=='shaker':
        y=sosfilt(butter(2, 5000,fs=SR,btype='highpass',output='sos'),rng.normal(size=len(t)))*np.exp(-t*38)
    else:
        y=(.65*np.sin(2*np.pi*1250*t)+.35*np.sin(2*np.pi*1870*t))*np.exp(-t*85)
    return y*np.minimum(t/.003,1)

def render(style):
    buf=np.zeros((N,2)); rng=np.random.default_rng(132)
    for b,d,m in MELODY:
        if style=='A': mix(buf,tone(m,d,'chip'),b,.25,-.05)
        if style=='B': mix(buf,tone(m,d,'piano'),b,.39,.02)
        if style=='C':
            mix(buf,tone(m,d,'flute'),b,.22,.10)
            mix(buf,tone(m,d*.75,'guitar'),b,.10,-.10)
    for i,(root,chord) in enumerate(CHORDS):
        b=4*i
        if style=='A':
            for j in range(8): mix(buf,tone(chord[[0,1,2,1,3,2,1,2][j]],.35,'tri'),b+j*.5,.13,.20)
            for j in (0,2): mix(buf,tone(root+(0 if j==0 else 7),.85,'tri'),b+j,.22,-.15)
        elif style=='B':
            for j,n in enumerate([root,*chord,*chord[::-1]]):
                if j==8: break
                mix(buf,tone(n,.8 if j else 2.2,'piano'),b+j*.5,.17 if j else .28,-.23 if j%2 else .16)
        else:
            for j,off in enumerate((0,1.5,2.5,3.5)):
                for k,n in enumerate(chord): mix(buf,tone(n,.40 if j else .68,'guitar'),b+off+k*.012,.080,-.24+k*.10)
            for off,n in [(0,root),(2,root+7),(3.5,root+12)]: mix(buf,tone(n,.80 if off!=3.5 else .32,'bass'),b+off,.24,-.04)
            for j in range(8): mix(buf,percussion(rng,'shaker'),b+j*.5,.035 if j%2 else .019,.34)
            for off in (1.5,3): mix(buf,percussion(rng,'rim'),b+off,.027,-.24)
    if style!='A':
        dry=buf.copy()
        for delay,gain in [(0.047,.10),(.081,.085),(.139,.055),(.213,.028)]: buf+=np.roll(dry[:,::-1],round(delay*SR),axis=0)*gain
    # Match RMS rather than peaks across the comparison; keep ample headroom.
    buf-=buf.mean(axis=0); rms=np.sqrt(np.mean(buf**2)); buf*=min(.105/rms,.85/np.max(np.abs(buf)))
    pcm=np.round(buf*32767).astype(np.int16)
    return pcm

if __name__=='__main__':
    for style,name in [('A','retro_classico'),('B','cozy_moderno'),('C','cozy_retro_hibrido')]:
        pcm=render(style); wavfile.write(OUT/f'{style}_{name}.wav',SR,pcm)
        assert np.array_equal(pcm,render(style))
        print(name, 'seconds',len(pcm)/SR,'peak',round(np.abs(pcm.astype(float)).max()/32767,4),'RMS',round(np.sqrt(np.mean((pcm.astype(float)/32767)**2)),4),'loop delta',np.abs(pcm[0].astype(int)-pcm[-1].astype(int)).tolist())
