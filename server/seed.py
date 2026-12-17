"""Одноразовое наполнение таблицы фиктивными игроками (посмотреть UI).

Запуск из папки server/ (сервер может быть запущен или нет — без разницы):

    python seed_demo.py           # добавить демо-игроков (идемпотентно)
    python seed_demo.py --clear   # удалить всех демо-игроков

Демо-игроки помечены префиксом "demo-" в player_id, поэтому не смешиваются
с настоящими. Клиент подхватит их автоматически: статистика покажет полный
топ, а твой игрок (если ещё не играл со счётом 0) встанет в самый низ
списка со своим реальным местом.
"""

import sqlite3
import sys
import time

DB_PATH = "scores.db"
MARKER = "demo-"

# (ник, текущий счёт). best = current + небольшой «старый рекорд»,
# у пары игроков best выше current — виден эффект «current/best».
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
        print(f"Удалено демо-игроков: {deleted}")
        conn.close()
        return

    existing = conn.execute(
        "SELECT COUNT(*) FROM players WHERE player_id LIKE ?", (MARKER + "%",)
    ).fetchone()[0]
    if existing:
        print(f"Демо-игроки уже есть ({existing} шт.) — ничего не делаю.")
        conn.close()
        return

    now = int(time.time())
    rows = []
    for i, (name, current) in enumerate(DEMO_PLAYERS):
        # У большинства best чуть выше current (старый рекорд), у топ-1 равны.
        best = current if i == 0 else current + (137 * (len(DEMO_PLAYERS) - i)) % 900
        rows.append((f"{MARKER}{i:03d}", name, current, best, now - i * 60))

    conn.executemany(
        "INSERT OR IGNORE INTO players (player_id, name, current_score, best_score, updated_at)"
        " VALUES (?, ?, ?, ?, ?)",
        rows,
    )
    conn.commit()
    print(f"Добавлено демо-игроков: {conn.total_changes}")
    conn.close()


if __name__ == "__main__":
    main()
