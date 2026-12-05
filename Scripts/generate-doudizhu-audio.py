"""Generate bundled, offline Dou Dizhu effects and Mandarin callouts on macOS."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import math
import argparse
import json
import random
import struct
import subprocess
import tempfile
import wave

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "OfflineGames" / "Audio"
OUTPUT.mkdir(exist_ok=True)
RATE = 22050
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--letters-only", action="store_true", help="Regenerate only J/Q/K/A callouts")
args = parser.parse_args()


def effect(name, seconds, sample):
    if args.letters_only:
        return
    rng = random.Random(42)
    with wave.open(str(OUTPUT / f"ddz_fx_{name}.wav"), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, sample(i / RATE, seconds, rng))) * 24000)) for i in range(int(RATE * seconds))))


def notes(frequencies, length=0.1):
    def sample(t, duration, rng):
        index = min(len(frequencies) - 1, int(t / length))
        local = t - index * length
        return math.sin(2 * math.pi * frequencies[index] * local) * math.exp(-local * 28) * min(1, local * 500) * 0.4
    return sample


effect("select", 0.055, notes([850], 0.055))
effect("single", 0.16, notes([420], 0.16))
effect("pair", 0.24, notes([440, 560], 0.12))
effect("triple", 0.3, notes([390, 490, 590]))
effect("four", 0.4, notes([330, 440, 550, 660]))
effect("straight", 0.6, notes([330, 390, 440, 490, 550, 660]))
effect("pair_straight", 0.72, notes([330, 330, 440, 440, 550, 550], 0.12))
effect("bomb", 0.95, lambda t, d, r: (r.uniform(-1, 1) * 0.6 + math.sin(2 * math.pi * (55 - t * 22) * t) * 0.5) * math.exp(-t * 5) * min(1, t * 180))
effect("plane", 0.85, lambda t, d, r: (r.uniform(-1, 1) * 0.16 + math.sin(2 * math.pi * (130 + 270 * t) * t) * 0.26) * math.sin(math.pi * t / d) ** 2)
effect("rocket", 1.0, lambda t, d, r: (r.uniform(-1, 1) * 0.24 + math.sin(2 * math.pi * (180 + 640 * t) * t) * 0.24) * math.sin(math.pi * t / d) ** 2)

# Spoken card names are intentionally separate from the printed J/Q/K/A.
# Giving uppercase Latin letters to Chinese TTS produces "大写 Q".
RANKS = {3: "三", 4: "四", 5: "五", 6: "六", 7: "七", 8: "八", 9: "九", 10: "十", 11: "勾", 12: "圈", 13: "凯", 14: "尖", 15: "二", 16: "小王", 17: "大王"}
phrases = {f"single_{rank}": text for rank, text in RANKS.items()}
phrases.update({f"pair_{rank}": "对" + RANKS[rank] for rank in range(3, 16)})
phrases.update({f"triple_{rank}": "三个" + RANKS[rank] for rank in range(3, 16)})
phrases.update({"tripleSingle": "三带一", "triplePair": "三带二", "straight": "顺子", "pairStraight": "连对", "tripleStraight": "飞机", "airplaneSingles": "飞机带单", "airplanePairs": "飞机带对", "fourSingles": "四带二", "fourPairs": "四带两对", "bomb": "炸弹", "rocket": "王炸"})
(OUTPUT / "ddz_voice_manifest.json").write_text(json.dumps(phrases, ensure_ascii=False, indent=2) + "\n")


def voice(item):
    name, text = item
    with tempfile.TemporaryDirectory(prefix="ddz-voice-") as directory:
        intermediate = Path(directory) / "voice.aiff"
        subprocess.run(["say", "-v", "Tingting", "-r", "245", "-o", str(intermediate), text], check=True, stdout=subprocess.DEVNULL)
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@22050", "-c", "1", str(intermediate), str(OUTPUT / f"ddz_voice_{name}.wav")], check=True, stdout=subprocess.DEVNULL)


with ThreadPoolExecutor(max_workers=3) as pool:
    items = list(phrases.items())
    if args.letters_only:
        items = [(name, text) for name, text in items if any(name == f"{kind}_{rank}" for kind in ["single", "pair", "triple"] for rank in range(11, 15))]
    list(pool.map(voice, items))
print(f"Generated {len(items)} Mandarin callouts in {OUTPUT}")
