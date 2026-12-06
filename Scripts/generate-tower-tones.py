"""Original short, band-limited feature-phone-style cues. No external assets."""
import math
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'OfflineGames' / 'Tower' / 'Audio'
ROOT.mkdir(exist_ok=True)
for name,notes in {'release':[520,390], 'thud':[155,94], 'align':[523,659,784], 'miss':[330,247,185,123], 'roof':[523,659,784,1046]}.items():
    duration = .043 if name == 'release' else .08
    out = []
    for f in notes:
        for i in range(round(24000*duration)):
            t = i/24000
            env = min(1,t/.004)*min(1,(duration-t)/.014)*math.exp(-t/(duration*.82))
            phase = 2*math.pi*f*t
            out.append(round(11000*env*(math.sin(phase)+.23*math.sin(3*phase)+.11*math.sin(5*phase))))
    with wave.open(str(ROOT/f'tower_{name}.wav'), 'wb') as wav:
        wav.setparams((1,2,24000,0,'NONE','not compressed'));wav.writeframes(struct.pack('<'+'h'*len(out),*out))
