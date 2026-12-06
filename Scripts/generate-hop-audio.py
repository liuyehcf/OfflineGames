"""Render original mono cues for Hop. Standard library only; no source recordings."""
import math
import struct
import wave
from pathlib import Path

RATE = 32000
OUT = Path(__file__).resolve().parents[1] / 'OfflineGames' / 'Hop' / 'Audio'
OUT.mkdir(exist_ok=True)


def render(name, duration, notes):
    samples = [0.] * round(RATE * duration)
    for start, hz, length, gain, bend, decay in notes:
        phase = 0.
        offset = round(start * RATE)
        for i in range(min(round(length * RATE), len(samples)-offset)):
            t = i / RATE
            phase += 2 * math.pi * hz * (1 + bend * math.exp(-t/0.024)) / RATE
            env = min(1, t/0.007) * math.exp(-t/decay) * min(1, (length-t)/0.018)
            # Soft, hollow spring with a transient that dies away before its fundamental.
            samples[offset+i] += gain*env*(math.sin(phase) + 0.29*math.sin(2*phase)*math.exp(-t/0.052) + 0.13*math.sin(3*phase)*math.exp(-t/0.035))
    with wave.open(str(OUT/f'hop_{name}.wav'), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        f.writeframes(struct.pack('<'+'h'*len(samples), *(round(math.tanh(x)*27000) for x in samples)))


# The first pad takes ~0.60 s of charge (five beats). Charge tops out at 1.15 s;
# the final note rings out instead of implying that distance keeps increasing.
pitches = (131, 165, 196, 220, 262, 330, 349, 392, 440, 523, 659)
render('charge', 1.32, [(i*0.112, f, 0.14 if i<10 else 0.20, 0.62-i*0.019, 0.19, 0.052) for i,f in enumerate(pitches)])
render('lift', 0.14, [(0,330,.14,.36,-.65,.052)])
render('land', 0.18, [(0,122,.15,.72,.9,.04),(.009,285,.09,.16,.3,.035)])
render('center', 0.30, [(0,440,.16,.43,.04,.072),(.085,659,.20,.45,.03,.08)])
render('bonus', 0.39, [(i*.074,f,.17,.42,.02,.07) for i,f in enumerate((523,659,784,1046))])
render('fall', 0.34, [(0,112,.30,.6,2.5,.12),(.16,72,.15,.48,.65,.05)])
