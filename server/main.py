"""Terminal Rogue — глобальная таблица рекордов.

Один файл, SQLite-файл рядом. Запуск:

    pip install -r requirements.txt
    python main.py                 # http://127.0.0.1:8000 (docs: /docs)

Эндпоинты:
    POST /score       {player_id, name, score}      → обновить счёт, вернуть места
    POST /name        {player_id, name}             → обновить ТОЛЬКО ник,
                        не трогая очки (клиент вызывает при смене ника в
                        menu_settings, чтобы menu_statistics сразу показал
                        актуальное имя, не дожидаясь следующей отправки счёта)
    GET  /leaderboard mode=current|best&limit&player_id → топ-N + место игрока;
                        каждая позиция несёт ОБА показателя: score (по чему
                        фильтруем/сортируем) и best (рекорд за всё время);
                        «you» всегда содержит rank, name, score и best
    GET  /            → health check

Клиент в игре — scripts/net/leaderboard_client.gd (autoload LeaderboardClient),
по умолчанию стучится на http://127.0.0.1:8000. Адрес прод-сервера меняется
в игре через user://leaderboard.cfg либо константой DEFAULT_SERVER_URL.

Модель счёта (легкая защита от накрутки, выбрана по согласованию):
    current_score — последний отправленный счёт забега (может упасть до 0
                    после смерти и расти заново в новом забеге);
    best_score    — максимум по всем отправкам, не падает никогда.
Валидация: отправка отклоняется, если score прыгает выше
old_current + MAX_STEP_PER_SUBMIT и при этом больше FRESH_RUN_LIMIT
(новый забег всегда начинается с малых чисел — первые чекпоинты проходят).
"""

import sqlite3
import threading
import time
from contextlib import contextmanager

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

# ── Настройки ────────────────────────────────────────────────────────────

DB_PATH = "scores.db"

# Максимальный прирост счёта между двумя отправками (чекпоинт = новая комната).
MAX_STEP_PER_SUBMIT = 2000
# Счёт меньше этого порога считается началом нового забега — принимается всегда.
FRESH_RUN_LIMIT = 500

MAX_NAME_LEN = 16
MAX_SCORE = 10_000_000
MAX_LIMIT = 100

# ── Приложение ──────────────────────────────────────────────────────────

app = FastAPI(title="Terminal Rogue Leaderboard")

# Godot-клиент шлет обычные запросы; CORS на всякий случай для веб-экспорта.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

_db_lock = threading.Lock()


@contextmanager
def _db():
    conn = sqlite3.connect(DB_PATH)
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS players (
            player_id     TEXT PRIMARY KEY,
            name          TEXT NOT NULL,
            current_score INTEGER NOT NULL DEFAULT 0,
            best_score    INTEGER NOT NULL DEFAULT 0,
            updated_at    INTEGER NOT NULL
        )
        """
    )
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


class ScoreIn(BaseModel):
    player_id: str = Field(min_length=6, max_length=64)
    name: str = Field(default="Player", max_length=MAX_NAME_LEN)
    score: int = Field(ge=0, le=MAX_SCORE)


class NameIn(BaseModel):
    player_id: str = Field(min_length=6, max_length=64)
    name: str = Field(default="Player", max_length=MAX_NAME_LEN)


def _sanitize_name(name: str) -> str:
    """Пустой/состоящий из пробелов ник заменяем на дефолтный, как на клиенте."""
    cleaned = name.strip()[:MAX_NAME_LEN]
    return cleaned if cleaned else "Player"


def _rank(conn: sqlite3.Connection, column: str, score: int) -> int:
    """Место: сколько игроков строго выше + 1. Одинаковый счёт = одинаковое место."""
    row = conn.execute(
        f"SELECT COUNT(*) FROM players WHERE {column} > ?", (score,)
    ).fetchone()
    return int(row[0]) + 1


@app.get("/")
def health() -> dict:
    with _db() as conn:
        total = conn.execute("SELECT COUNT(*) FROM players").fetchone()[0]
    return {"ok": True, "service": "terminal-rogue-leaderboard", "players": total}


@app.post("/score")
def post_score(payload: ScoreIn) -> dict:
    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT current_score, best_score FROM players WHERE player_id = ?",
                (payload.player_id,),
            ).fetchone()

            if row is None:
                current, best = payload.score, payload.score
                conn.execute(
                    "INSERT INTO players (player_id, name, current_score, best_score, updated_at)"
                    " VALUES (?, ?, ?, ?, ?)",
                    (payload.player_id, _sanitize_name(payload.name), current, best, int(time.time())),
                )
            else:
                old_current, old_best = int(row[0]), int(row[1])
                if (
                    payload.score > old_current + MAX_STEP_PER_SUBMIT
                    and payload.score > FRESH_RUN_LIMIT
                ):
                    # Прыжок, который не объяснить ни продолжением забега,
                    # ни началом нового — похоже на накрутку.
                    raise HTTPException(
                        status_code=422,
                        detail={
                            "ok": False,
                            "reason": "score_jump_rejected",
                            "server_current": old_current,
                            "max_accepted": max(old_current + MAX_STEP_PER_SUBMIT, FRESH_RUN_LIMIT),
                        },
                    )
                current = payload.score
                best = max(old_best, current)
                conn.execute(
                    "UPDATE players SET name = ?, current_score = ?, best_score = ?, updated_at = ?"
                    " WHERE player_id = ?",
                    (_sanitize_name(payload.name), current, best, int(time.time()), payload.player_id),
                )

            rank_current = _rank(conn, "current_score", current)
            rank_best = _rank(conn, "best_score", best)

    return {
        "ok": True,
        "current": current,
        "best": best,
        "rank_current": rank_current,
        "rank_best": rank_best,
    }


@app.post("/name")
def post_name(payload: NameIn) -> dict:
    """Обновить ТОЛЬКО ник игрока (очки не трогаем).

    Если игрока на сервере ещё нет — создаём запись с нулевыми очками,
    чтобы таблица сразу знала его имя.
    """
    name = _sanitize_name(payload.name)
    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT 1 FROM players WHERE player_id = ?", (payload.player_id,)
            ).fetchone()
            if row is None:
                conn.execute(
                    "INSERT INTO players (player_id, name, current_score, best_score, updated_at)"
                    " VALUES (?, ?, 0, 0, ?)",
                    (payload.player_id, name, int(time.time())),
                )
            else:
                conn.execute(
                    "UPDATE players SET name = ?, updated_at = ? WHERE player_id = ?",
                    (name, int(time.time()), payload.player_id),
                )
    return {"ok": True, "name": name}


@app.get("/leaderboard")
def leaderboard(
    mode: str = Query(default="current"),
    limit: int = Query(default=25, ge=1, le=MAX_LIMIT),
    player_id: str | None = Query(default=None),
) -> dict:
    column = {"current": "current_score", "best": "best_score"}.get(mode)
    if column is None:
        raise HTTPException(status_code=400, detail="mode must be 'current' or 'best'")

    with _db_lock:
        with _db() as conn:
            rows = conn.execute(
                f"SELECT player_id, name, current_score, best_score FROM players"
                f" ORDER BY {column} DESC, updated_at ASC LIMIT ?",
                (limit,),
            ).fetchall()
            entries = [
                {
                    "rank": i + 1,
                    "player_id": r[0],
                    "name": r[1],
                    "score": int(r[2]),
                    "best": int(r[3]),
                }
                for i, r in enumerate(rows)
            ]

            you = None
            if player_id:
                row = conn.execute(
                    "SELECT name, current_score, best_score FROM players WHERE player_id = ?",
                    (player_id,),
                ).fetchone()
                if row:
                    # «you» всегда показывает оба показателя, но rank
                    # считается по той колонке, которую запросили в mode.
                    current_score, best_score = int(row[1]), int(row[2])
                    ranked_value = best_score if column == "best_score" else current_score
                    you = {
                        "rank": _rank(conn, column, ranked_value),
                        "name": row[0],
                        "score": current_score,
                        "best": best_score,
                    }

    return {"mode": mode, "entries": entries, "you": you}


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=8000)
