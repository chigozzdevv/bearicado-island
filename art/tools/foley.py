"""Original procedural location and character sounds for Bearicado Island.

Render offline with Python, NumPy and SciPy. Import the generated WAVs in
Godot. Voices and one-shots stay mono for positional playback. Local cues
and the continuous environment keep the stereo reflections.
"""
import math
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "audio"
TAU = math.tau


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def rms(x):
    return np.sqrt(np.mean(x*x)) + 1.e-10


def band(x, lo, hi):
    return sosfilt(butter(2, (lo, hi), btype="band", fs=RATE, output="sos"), x)


def noise(r, t, lo, hi):
    y = band(r.normal(size=t.size), lo, hi)
    return y / rms(y)


def wave_at(hz):
    return np.sin(TAU / RATE * np.cumsum(hz))


def hit(t, at, rise, fade):
    dt = np.maximum(t-at, 0)
    return (1-np.exp(-dt/rise)) * np.exp(-dt/fade)


def knock(t, at, modes, pitch=1, decay=1):
    """Damped, inharmonic resonator bank with a slight pitch fall."""
    dt = np.maximum(0, t-at)
    phase = TAU * pitch * (dt + 0.0006*(1-np.exp(-dt*98)))
    return sum(gain*np.sin(hz*phase)*np.exp(-dt/(life*decay)) for hz, gain, life in modes)


def grains(r, t, start, width, count, lo, hi, length):
    # Short irregular pinches of energy, for breaking ice and loose grit.
    pulses = np.zeros_like(t)
    for _ in range(count):
        i = int(RATE * (start + width*r.random()**1.6))
        n = min(int(RATE*r.uniform(.35, 1.75)*length), len(t)-i)
        if n>2:
            pulses[i:i+n] += np.hanning(n)*r.uniform(.2, 1.4)
    return pulses * noise(r, t, lo, hi)


def space(r, dry, depth=.22, size=1., stereo=False):
    """Shared outdoor field with early timber reflections and a far bank."""
    t = time(1.05*size)
    common = noise(r,t,115,2300)
    channels = []
    for _ in range(2 if stereo else 1):
        early = np.zeros_like(t)
        for at, volume in ((.013,.42),(.023,-.30),(.038,.26),(.064,.14),(.117,.12)):
            early[round(at*size*RATE*r.uniform(.87,1.13))] = volume
        texture = .62*common + .76*noise(r,t,125,4100)
        field = texture*(hit(t,.021*size,.009,.083*size) +
                         .48*hit(t,.137*size,.023,.183*size) +
                         .20*hit(t,.295*size,.014,.171*size))
        wet = fftconvolve(dry, early+field*.016)[:len(dry)]
        wet = band(wet, 67, 4300)
        channels.append(dry + wet*depth*rms(dry)/rms(wet))
    return np.stack(channels,axis=-1) if stereo else channels[0]


WOOD = [(82,.60,.085),(144,.60,.057),(221,.49,.048),(408,.26,.047),(598,.13,.044)]
CLOTH = [(118,.50,.04),(183,.37,.023),(269,.11,.028)]
CHIME = [(545,.53,.23),(1137,.52,.195),(1959,.37,.12),(2701,.35,.112),(4133,.21,.086)]


def blast(r):
    # A compact wide transitory front, non-tonal low mass and secondary
    # ridges with independently moving stereo returns.
    t=time(1.47)
    air=noise(r,t,1200,14100)*hit(t,0,.00012,.012)
    body=noise(r,t,94,610)*hit(t,.001,.0019,.064)
    mids=noise(r,t,360,4510)*hit(t,.002,.0007,.032)
    pulse=wave_at(52+128*np.exp(-t*64))*hit(t,.0007,.0016,.054)
    scatter=grains(r,t,.006,.044,12,1000,7100,.009)
    low=noise(r,t,42,189)*hit(t,.018,.010,.131)
    crack=.98*air + .78*mids + .53*body + .86*pulse + .22*scatter
    dry=np.tanh(crack*1.74)+.20*low
    dry+=.079*noise(r,t,270,2200)*hit(t,.103,.005,.086)
    dry+=.13*knock(t,.068,CHIME,1.12,.35)
    return space(r,dry,.52,1.19,True)


def gear(r, short=False):
    t=time(.19 if short else 1.49)
    slide=noise(r,t,560,5600)
    y=np.zeros_like(t)
    if not short:
        for at,dur in [(.025,.098),(.46,.22),(.89,.09),(1.17,.097)]:
            y+=.047*slide*hit(t,at,.024,dur*.65)
            y+=.070*grains(r,t,at,dur,23,1020,5900,.011)
    for at,weight in ([(0,1)] if short else [(.099,.35),(.147,.42),(.43,.28),(.714,.15),
                                           (.961,.81),(.981,.56),(1.213,.50),(1.283,.66)]):
        pitch=r.uniform(.83,1.4)
        y+=weight*(.61*knock(t,at,WOOD,pitch*1.8,.26)
                  +.27*knock(t,at,CHIME,pitch,.18)+.68*slide*hit(t,at,.0003,.007))
    return space(r,y,.14,.48)


def splinter(r, collapse=False):
    t=time(1.85 if collapse else .84)
    pitch=r.uniform(.83,1.07)
    y=knock(t,.001,WOOD,pitch)
    y+=.71*noise(r,t,118,1370)*hit(t,0,.0005,.043)
    y+=.48*grains(r,t,.005,.17,26,550,8790,.011)
    y+=.42*knock(t,r.uniform(.078,.134),WOOD,1.28,.63)
    if collapse:
        y+=1.45*noise(r,t,47,310)*hit(t,.09,.025,.281)
        y+=.47*grains(r,t,.11,.92,91,220,6110,.026)
        for at in sorted(r.uniform(.095,1.08,14)):
            y+=r.uniform(.42,1.28)*(1.4-at)*knock(t,at,WOOD,r.uniform(.7,1.8))
    return space(r,y,.39)


def ice(r):
    t=time(1.31)
    y=noise(r,t,94,275)*hit(t,.008,.003,.086)
    y+=.54*grains(r,t,.012,.38,48,1510,12000,.019)
    y+=.85*noise(r,t,182,6400)*hit(t,.001,.0005,.026)
    for i in range(5):
        at=r.uniform(.012,.23)
        dt=np.maximum(t-at,0)
        y+=.18*wave_at(r.uniform(267,1343)+1954*np.exp(-dt*r.uniform(22,51)))*hit(t,at,.002,.074)
    return space(r,y,.38,1.1)


def step(r, surface):
    t=time(.51)
    toe=r.uniform(.084,.143)
    landing=hit(t,0,.006,.036)+.59*hit(t,toe,.006,.041)
    roll=hit(t,.017,.031,.084)
    y=.54*knock(t,.006,CLOTH,r.uniform(.7,1.4))+.37*noise(r,t,48,123)*landing
    if surface=="board":
        y+=.67*knock(t,.002,WOOD,r.uniform(1.,1.34))
        y+=.40*knock(t,toe,WOOD,r.uniform(.89,1.3),.7)
        y+=.31*noise(r,t,380,2910)*landing
    elif surface=="ice":
        y+=.28*noise(r,t,650,5010)*landing
        y+=.24*grains(r,t,toe,.12,24,2900,12180,.010)
        y+=.22*knock(t,.009,CHIME,.72,.33)
        y+=.30*noise(r,t,173,298)*roll
    else:
        comp=r.uniform(280,520)
        y+=noise(r,t,comp,comp*3.1)*(.33*landing+.26*roll)
        y+=.15*grains(r,t,0,.13,58,770,4600,.009)
        y+=.20*grains(r,t,toe,.10,34,2351,8910,.006)
        y+=.09*wave_at(550+noise(r,t,2,19)*53+t*650)*roll
    y+=.047*noise(r,t,955,5188)*hit(t,.04,.024,.105)
    return space(r,y,.12,.43)


def contact(r, heavy=False):
    t=time(.68)
    y=knock(t,.001,CLOTH,r.uniform(.61,.96))
    y+=.83*noise(r,t,76,340)*hit(t,0,.003,.072)
    y+=.94*noise(r,t,233,2512)*hit(t,.006,.0006,.023)
    y+=.32*grains(r,t,0,.065,12,500,5900,.017)
    y+=noise(r,t,96,551)*hit(t,.034,.015,.136)*(.49 if heavy else .17)
    if heavy:
        y+=.48*noise(r,t,760,2400)*hit(t,.05,.02,.129)
        y+=knock(t,.011,WOOD,.69,1.54)
    return space(r,y,.17,.52)


def fall(r):
    t=time(1.15)
    y=.41*noise(r,t,112,740)*hit(t,.002,.009,.072)
    y+=.85*noise(r,t,42,155)*hit(t,.019,.009,.094)
    y+=.22*grains(r,t,.021,.31,64,671,4611,.028)
    y+=.41*knock(t,.136,CLOTH,.69)
    y+=.17*noise(r,t,223,711)*hit(t,.17,.02,.112)
    return space(r,y,.20)

def powder(r):
    t=time(.42)
    y=noise(r,t,232,1605)*hit(t,.001,.002,.038)
    y+=.33*grains(r,t,.008,.19,25,1450,7280,.013)
    return space(r,y,.14,.46)

def swish(r):
    t=time(.52)
    peak=r.uniform(.136,.163)
    p=(t-peak)
    y=noise(r,t,65,370)*np.exp(-(p/.091)**2)
    y+=noise(r,t,140,1402)*np.exp(-(p/.049)**2)
    y+=.48*noise(r,t,811,5100)*np.exp(-((p+.022)/.043)**2)
    y+=.22*wave_at(349+691*np.exp(-((p+.023)/.052)**2))*np.exp(-(p/.069)**2)
    return space(r,y,.15,.62)


def growl(r):
    # Two imperfectly coupled sources, moving vocal folds and a noisy
    # aspiration layer driven through a changing set of formants.
    t=time(1.29)
    p=r.uniform(.83,1.07)
    drift=noise(r,t,2,14)
    turbulence=noise(r,t,48,291)
    hz=p*(46+42*np.exp(-((t-.32)/.22)**2)+drift*4+turbulence*8)
    phase=np.cumsum(hz/RATE)
    folds=np.sin(TAU*phase)*.6+np.maximum(0,np.sin(TAU*phase))**7
    folds+=.42*np.sign(np.sin(TAU*(phase*.48+drift*.009)))
    folds+=.25*noise(r,t,175,1510)+.075*noise(r,t,1060,6140)
    folds=np.tanh(folds*2)
    air=noise(r,t,125,2300)
    bark=hit(t,.005,.031,.52)+.44*hit(t,.16,.021,.147)+.21*hit(t,.59,.08,.12)
    throat=np.sin(phase*TAU*.34)
    y=(.73*band(folds,72,247)+1.24*band(folds,269,592)+.68*band(folds,865,1373)
       +.38*band(folds,1731,3299))
    y+=.15*noise(r,t,92,466)+.047*air
    y=np.tanh(y*1.7)*bark*(.81+.14*throat+.065*drift)
    y+=.095*air*hit(t,.73,.102,.132)
    return space(r,y,.23,.88)


def bell(r):
    t=time(2.16)
    modes=[(209,.54,.72),(417,.79,.52),(502,.29,.24),(623,.38,.45),
           (835,.46,.47),(1106,.16,.28),(1258,.27,.21),(1653,.16,.119)]
    y=knock(t,.001,modes,1.)+.36*knock(t,.003,modes,1.003)
    y+=.43*noise(r,t,680,5183)*hit(t,0,.001,.017)
    return space(r,y,.29,1.2)


def valley(r):
    # Equal-power overlap. No endpoint fade or discontinuous noise loop.
    t=time(24)
    swell=np.sin(TAU*t/9.5)*.22+np.sin(TAU*t/5.7)*.14+.057*noise(r,t,.4,1.7)
    common=noise(r,t,39,261)
    voices=[]
    for side in [0,1]:
        gust=1.+swell+.16*np.sin(TAU*t/11.+side*3.)
        y=(.64*common+.47*noise(r,t,63,385)+.32*noise(r,t,306,1030))*gust
        y+=.37*noise(r,t,447,550)*np.maximum(swell,0)*1.3
        y+=.124*noise(r,t,1570,5550)*gust**2
        # Distant pine creaks, spaced differently on each side of the valley.
        for at in [3.1+6*side,15.4+2.1*side]:
            y+=.51*knock(t,at,WOOD,.89,.91)
            y+=.18*noise(r,t,480,1951)*hit(t,at,.022,.28)
            y+=.18*wave_at(472+16*np.sin(29*t)+7*noise(r,t,3,12))*hit(t,at,.067,.41)
        n=2*RATE
        phase=np.linspace(0,np.pi/2,n)
        y[:n]=y[:n]*np.sin(phase)+y[-n:]*np.cos(phase)
        voices.append(y[:-n])
    return np.stack(voices,axis=1)


def write(name, samples, level, loop=False):
    y=samples.copy()
    # Headroom is set per stem and independent of the user's volume setting.
    if not loop:
        y[:32]*=np.linspace(0,1,32).reshape((32,)+(1,)*(y.ndim-1))
        n=round(.035*RATE)
        y[-n:]*=np.linspace(1,0,n).reshape((n,)+(1,)*(y.ndim-1))
    norm=np.max(np.abs(y))
    if not np.isfinite(norm) or norm<1.e-6:
        raise ValueError(name)
    y*=level/norm
    with wave.open(str(OUT/(name+".wav")),"wb") as clip:
        clip.setparams((1 if y.ndim==1 else 2,2,RATE,0,"NONE","not compressed"))
        clip.writeframes(np.rint(y*32767).astype("<i2").tobytes())
    print(f"{name:16s} {len(y)/RATE:.2f}s  {20*np.log10(rms(y)):.1f} dB RMS")


def render():
    OUT.mkdir(parents=True,exist_ok=True)
    for name, factory, count, gain in [
        ("rifle",blast,3,.90),("reload",gear,2,.82),("empty",lambda r:gear(r,True),1,.56),
        ("gate",splinter,3,.86),("collapse",lambda r:splinter(r,True),1,.89),
        ("thud",fall,2,.85),("snow",powder,2,.73),
        ("ice",ice,3,.80),("blade_hit",contact,3,.83),("hurt",lambda r:contact(r,True),2,.75),
        ("bear",growl,3,.69),("swish",swish,1,.71),("bell",bell,1,.66),
        ("snow_step",lambda r:step(r,"snow"),4,.69),
        ("board_step",lambda r:step(r,"board"),3,.63),
        ("ice_step",lambda r:step(r,"ice"),3,.66),("wind",valley,1,.37)
    ]:
        for i in range(count):
            variant=name+"_"+chr(97+i) if name=="snow_step" else name+("_"+chr(97+i) if i else "")
            seed=int.from_bytes(variant.encode(),"big")
            write(variant,factory(np.random.default_rng(seed)),gain,name=="wind")


if __name__=="__main__":
    render()
