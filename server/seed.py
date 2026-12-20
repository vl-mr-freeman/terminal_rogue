"""One-time fill of the table with fake players (to preview the UI).

Run from the server/ folder (the server may or may not be running):

    python seed.py           # add demo players (idempotent)
    python seed.py --clear   # remove all demo players

Demo players carry the "demo-" prefix in player_id, so they never mix
with real ones. The client picks them up automatically: the statistics
menu shows the full top, and your player (if it has not played yet and
has score 0) lands at the bottom with its real rank.
"""

import sqlite3
import sys
import time

DB_PATH = "scores.db"
MARKER = "demo-"

# (nickname, current score). best = current + a small "old record",
# for a few players best is higher than current to show current/best.
DEMO_PLAYERS = [
    ("NightOwl", 15400), ("GLITCH_FOX", 14250), ("PixelReaper", 13100),
    ("Vector", 12750), ("NoScope42", 11200), ("CrtKing", 10850),
    ("Rogue999", 10100), ("BitCrusher", 9600), ("HexHunter", 9000),
    ("StaticNoise", 8450), ("Terminal_7", 7800), ("VoidWalker", 7200),
    ("AimBotNot", 6600), ("SegFault", 6100), ("LagWizard", 5500),
    ("CrtBurn", 5000), ("NullPointer", 4450), ("ByteBandit", 3900),
    ("TurboRat", 3400), ("GlitchWitch", 2950), ("StackSmash", 2500),
    ("Pixel_Pete", 2100), ("RoomRaider", 1700), ("CoinCollector", 1300),
    ("LowHP_Hero", 950), ("AFK_Alex", 600), ("OneShot_1Kill", 400),
    ("FirstRoom_Fan", 210), ("Tutorial_Tim", 90), ("DoorDasher", 40),
    ("FreshSpawn", 10),
]

SCHEMA = """
CREATE TABLE IF NOT EXISTS players (
    player_id     TEXT PRIMARY KEY,
    name          TEXT NOT NULL,
    current_score INTEGER NOT NULL DEFAULT 0,
    best_score    INTEGER NOT NULL DEFAULT 0,
    updated_at    INTEGER NOT NULL
)
"""


def main() -> None:
    clear = "--clear" in sys.argv
    conn = sqlite3.connect(DB_PATH)
    conn.execute(SCHEMA)

    if clear:
        deleted = conn.execute(
            "DELETE FROM players WHERE player_id LIKE ?", (MARKER + "%",)
        ).rowcount
        conn.commit()
        print(f"Demo players removed: {deleted}")
        conn.close()
        return

    existing = conn.execute(
        "SELECT COUNT(*) FROM players WHERE player_id LIKE ?", (MARKER + "%",)
    ).fetchone()[0]
    if existing:
        print(f"Demo players already present ({existing}), nothing to do.")
        conn.close()
        return

    now = int(time.time())
    rows = []
    for i, (name, current) in enumerate(DEMO_PLAYERS):
        # Most players have best slightly above current (old record), top-1 equal.
        best = current if i == 0 else current + (137 * (len(DEMO_PLAYERS) - i)) % 900
        rows.append((f"{MARKER}{i:03d}", name, current, best, now - i * 60))

    conn.executemany(
        "INSERT OR IGNORE INTO players (player_id, name, current_score, best_score, updated_at)"
        " VALUES (?, ?, ?, ?, ?)",
        rows,
    )
    conn.commit()
    print(f"Demo players added: {conn.total_changes}")
    conn.close()


if __name__ == "__main__":
    main()
