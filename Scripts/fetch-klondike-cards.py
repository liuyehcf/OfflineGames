"""Fetch public-domain traditional card faces for the XP-style solitaire."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import urllib.request

OUTPUT = Path(__file__).resolve().parents[1] / "OfflineGames" / "ClassicCards"
OUTPUT.mkdir(exist_ok=True)
BASE = "https://raw.githubusercontent.com/hayeah/playing-cards-assets/master/png"
SUITS = ["spades", "hearts", "clubs", "diamonds"]
RANKS = {1: "ace", 11: "jack", 12: "queen", 13: "king"}


def fetch(item):
    suit, rank = item
    name = RANKS.get(rank, str(rank))
    data = urllib.request.urlopen(f"{BASE}/{name}_of_{SUITS[suit]}.png", timeout=30).read()
    if not data.startswith(b"\x89PNG"):
        raise ValueError("Invalid card image")
    (OUTPUT / f"klondike_{suit}_{rank}.png").write_bytes(data)


with ThreadPoolExecutor(max_workers=6) as pool:
    list(pool.map(fetch, [(suit, rank) for suit in range(4) for rank in range(1, 14)]))
(OUTPUT / "NOTICE.txt").write_text("Traditional playing-card illustrations are public domain.\nSource: https://github.com/hayeah/playing-cards-assets\nOriginal artwork: https://code.google.com/p/vector-playing-cards/\n")
print("Fetched 52 public-domain classic card faces")
