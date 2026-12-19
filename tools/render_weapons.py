"""Render original dry mono weapon cues with short concrete-room reflections."""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io.wavfile import write

OUT = Path(__file__).resolve().parents[1] / 'godot/audio/weapons'
OUT.mkdir(parents=True, exist_ok=True)
R = 44100
rng = np.random.default_rng(1986)
t = np.arange(R) / R

def band(lo, hi):
    noise = sosfilt(butter(2, [lo, hi], fs=R, btype='band', output='sos'), rng.normal(size=R))
    return noise / noise.std()

def decay(s):
    return np.exp(-t/s)

def clank(delay, pitch):
    steel = sum(np.sin(2*np.pi*f*pitch*t) for f in (897,1570,2940,4210))
    return np.roll(steel*.15*decay(.018)+band(800,9700)*decay(.004), round(delay*R))

def render(name, dry, length, room):
    direct = np.tanh(dry)
    ir = band(150,3800)*decay(.11)*.0022
    ir[:730] = 0
    for delay, weight in ((.024,.16),(.047,-.12),(.079,.085),(.118,.049)):
        ir[int(delay*R)] += weight
    x = (direct + room*fftconvolve(direct,ir)[:R])[:int(R*length)]
    x[:8] *= np.linspace(0,1,8)
    x[-1800:] *= np.linspace(1,0,1800)
    write(OUT/(name+'.wav'), R, np.round(x*(28800/np.max(abs(x)))).astype('<i2'))

for name, bass, body, snap, tail, rack, room in [
        ('m60',76,205,1.3,.059,.059,1.2), ('ak',108,355,1.9,.035,.041,.85),
        ('pistol',141,510,2.4,.028,.029,1.35), ('launcher',53,112,.36,.093,.103,1)]:
    phase = 2*np.pi*bass*(t+.027*(1-decay(.013)))
    blast = (np.sin(phase)+.55*band(50,body))*decay(tail)
    blast += .87*band(body*.7,body*1.5)*decay(tail*.74)
    blast += snap*(band(1700,10600)*decay(.006)+.52*band(430,2400)*decay(.018))
    if name == 'launcher':
        blast += np.sin(2*np.pi*(200*t+.7*(1-decay(.012))))*decay(.063)
    render(name, blast+.32*clank(rack,1)+.21*clank(rack+.022,.69), .55, room)

render('drum_out', clank(0,.86)+clank(.065,.55)+band(150,1200)*decay(.085)*.22,.38,.55)
render('drum_in', clank(0,.44)+clank(.047,.83)+clank(.085,1.18)+band(65,320)*decay(.034),.36,.65)
