"""Terminal Rogue - leaderboard + run-state server.

Single file, SQLite database file next to it. Run:

    pip install -r requirements.txt
    python main.py                 # http://127.0.0.1:8000 (docs: /docs)

All game endpoints require a signed request: the client sends
X-Timestamp (unix seconds) and X-Signature = HMAC-SHA256(secret,
"<timestamp>:<raw body>", body is empty for GET requests). This keeps
third parties from writing to somebody else's device_id or from
replaying captured requests (timestamps outside +/- SIGN_TS_WINDOW are
rejected). The secret ships inside the game binary, so a determined
attacker who decompiles the client can still forge requests - that
residual risk needs server-side run validation and is out of scope here.

Identity model: the phone stores ONLY its device_id (user://
player_identity.cfg) plus game settings. The nickname lives on the
server exclusively and is delivered to the client by GET /player on
startup; the client pushes renames through POST /name and never
persists the name locally. On the very first launch the client pushes
the default name BEFORE fetching the profile, so GET /player never 404s
in normal flow (the record is created by POST /name).

Game modes: every run belongs to a mode - "pve" or "pvp" (training and
future modes are added to GAME_MODES). Scores, the leaderboard and the
run state are stored PER MODE:

    POST /run/commit   {player_id, mode, deltas: [{source, amount}],
                        state: {health, weapons, passive, room}}
        -> validates the batch, adds the delta sum to the run's current
        score of THAT mode ({mode}_current follows, {mode}_best is
        derived), stores the committed state for later restore.
        `room` is the number of the NEXT room the client will generate,
        so a restored run continues with matching enemy difficulty.
    POST /run/discard  {player_id, mode} -> the run of that mode died
        (or was reset): its state is deleted and {mode}_current is
        zeroed. The all-time {mode}_best is kept.
    GET  /run/state    ?player_id&mode -> the last committed run state
        of that mode (404 when there is no run in progress).
    POST /name         {player_id, name}   -> update ONLY the nickname.
    GET  /player       ?player_id          -> profile: name and
        per-mode {current, best} pairs (404 for unknown players).
    GET  /leaderboard  ?mode=pve|pvp&limit&player_id -> top-N of THAT
        mode ranked by its all-time best; every entry carries BOTH
        values: score (latest run) and best (all-time record), plus the
        requesting player's position.

Databases created before the modes existed are migrated automatically:
legacy current_score/best_score become the PvE columns, the single-run
run_state table is moved into `runs` as a PvE row. Nothing is lost.

Game client: scripts/net/leaderboard_client.gd (LeaderboardClient
autoload, signed transport) and scripts/core/run_sync.gd (RunSync
autoload, delta batching + restore), server address is the
DEFAULT_SERVER_URL constant so it cannot be redirected by editing
local files.
"""

import hashlib
import hmac
import json
import sqlite3
import threading
import time
from collections import defaultdict, deque
from contextlib import contextmanager

from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

app = FastAPI(title="Terminal Rogue Leaderboard")

# Godot client sends plain requests; CORS is a safety net for web export.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

DB_PATH = "scores.db"

SIGN_SECRET = "tr-sgn-9f2b7c4e1a8d5f60b3e7c1d2a4f6e8b0"
SIGN_TS_WINDOW = 300

# Режимы игры: счёт, таблица лидеров и состояние забега ведутся отдельно
# по каждому. Новые режимы (тренировка и т.д.) добавляются сюда - если
# режим без лидерборда, клиент просто не запрашивает его таблицу.
GAME_MODES = ("pve", "pvp")

MAX_SCORE = 10_000_000
MAX_NAME_LEN = 16
MAX_LIMIT = 100

MAX_DELTAS = 256
MAX_DELTA_AMOUNT = 1_000
MAX_COMMIT_POINTS = 50_000
MAX_WEAPONS = 8
MAX_PASSIVES = 16
MAX_PATH_LEN = 128
MAX_SOURCE_LEN = 32

RATE_WINDOW_SECONDS = 60.0
RATE_MAX_REQUESTS = 600

_db_lock = threading.Lock()
_rate_lock = threading.Lock()
_request_times: dict[str, deque] = defaultdict(deque)


@contextmanager
def _db():
    conn = sqlite3.connect(DB_PATH)
    _migrate(conn)
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def _migrate(conn: sqlite3.Connection) -> None:
    """Идемпотентные миграции схемы под режимы."""
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS players (
            player_id     TEXT PRIMARY KEY,
            name          TEXT NOT NULL,
            current_score INTEGER NOT NULL DEFAULT 0,
            best_score    INTEGER NOT NULL DEFAULT 0,
            pve_current   INTEGER NOT NULL DEFAULT 0,
            pve_best      INTEGER NOT NULL DEFAULT 0,
            pvp_current   INTEGER NOT NULL DEFAULT 0,
            pvp_best      INTEGER NOT NULL DEFAULT 0,
            updated_at    INTEGER NOT NULL
        )
        """
    )
    # Базы, созданные до появления режимов: добавляем колонки режимов.
    for column in ("pve_current", "pve_best", "pvp_current", "pvp_best"):
        try:
            conn.execute(
                f"ALTER TABLE players ADD COLUMN {column} INTEGER NOT NULL DEFAULT 0"
            )
        except sqlite3.OperationalError:
            pass  # колонка уже есть
    # Разовый перенос legacy-очков в PvE (все старые раны были PvE).
    # Колонки current_score/best_score остаются как источник миграции.
    conn.execute(
        """
        UPDATE players
        SET pve_current = current_score, pve_best = best_score
        WHERE (current_score > 0 OR best_score > 0)
              AND pve_current = 0 AND pve_best = 0
        """
    )
    # Состояние забега - по (игрок, режим) вместо одного слота.
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS runs (
            player_id  TEXT NOT NULL,
            mode       TEXT NOT NULL,
            score      INTEGER NOT NULL DEFAULT 0,
            health     REAL NOT NULL DEFAULT 0,
            weapons    TEXT NOT NULL DEFAULT '[]',
            passive    TEXT NOT NULL DEFAULT '',
            room       INTEGER NOT NULL DEFAULT 1,
            updated_at INTEGER NOT NULL,
            PRIMARY KEY (player_id, mode)
        )
        """
    )
    # Перенос старой единой таблицы run_state (все старые раны были PvE).
    # В совсем старых базах у run_state ещё нет колонки room — тогда
    # переносим с room = 1. Пустой список "[]" — не пассив, поэтому его
    # обрабатывает только /run/state (см. там).
    legacy_selects = (
        "SELECT player_id, 'pve', score, health, weapons, passive, room, updated_at FROM run_state",
        "SELECT player_id, 'pve', score, health, weapons, passive, 1, updated_at FROM run_state",
    )
    for select in legacy_selects:
        try:
            conn.execute(
                "INSERT OR IGNORE INTO runs"
                " (player_id, mode, score, health, weapons, passive, room, updated_at) "
                + select
            )
            conn.execute("DROP TABLE run_state")
            break
        except sqlite3.OperationalError:
            continue  # старой таблицы нет / другая схема — пробуем следующий вариант


class DeltaIn(BaseModel):
    source: str = Field(min_length=1, max_length=MAX_SOURCE_LEN)
    amount: int = Field(ge=1, le=MAX_DELTA_AMOUNT)


class RunStateIn(BaseModel):
    health: float = Field(ge=0.0, le=10_000.0)
    weapons: list[str] = Field(default_factory=list, max_length=MAX_WEAPONS)
    passive: str = Field(default="", max_length=MAX_PATH_LEN)
    passives: list[str] = Field(default_factory=list, max_length=MAX_PASSIVES)
    room: int = Field(default=1, ge=1, le=100_000)


class RunCommitIn(BaseModel):
    player_id: str = Field(min_length=6, max_length=64)
    mode: str = Field(default="pve", max_length=8)
    deltas: list[DeltaIn] = Field(min_length=1, max_length=MAX_DELTAS)
    state: RunStateIn


class RunDiscardIn(BaseModel):
    player_id: str = Field(min_length=6, max_length=64)
    mode: str = Field(default="pve", max_length=8)


class NameIn(BaseModel):
    player_id: str = Field(min_length=6, max_length=64)
    name: str = Field(default="Player", max_length=MAX_NAME_LEN)


def _verify_signature(request: Request, raw_body: bytes) -> None:
    timestamp_raw = request.headers.get("x-timestamp")
    signature = request.headers.get("x-signature")
    if timestamp_raw is None or signature is None:
        raise HTTPException(401, {"ok": False, "reason": "signature_missing"})
    try:
        timestamp = int(timestamp_raw)
    except ValueError:
        raise HTTPException(401, {"ok": False, "reason": "signature_bad"})
    if abs(time.time() - timestamp) > SIGN_TS_WINDOW:
        raise HTTPException(401, {"ok": False, "reason": "timestamp_stale"})
    message = str(timestamp).encode() + b":" + raw_body
    expected = hmac.new(SIGN_SECRET.encode(), message, hashlib.sha256).hexdigest()
    if not hmac.compare_digest(expected, signature):
        raise HTTPException(401, {"ok": False, "reason": "signature_bad"})


def _parse_json(model: type[BaseModel], raw_body: bytes) -> BaseModel:
    try:
        return model.model_validate_json(raw_body)
    except Exception:
        raise HTTPException(422, {"ok": False, "reason": "bad_payload"})


def _sanitize_name(name: str) -> str:
    cleaned = name.strip()[:MAX_NAME_LEN]
    return cleaned if cleaned else "Player"


def _validate_paths(state: RunStateIn) -> None:
    for path in state.weapons:
        if not path.startswith("res://") or len(path) > MAX_PATH_LEN:
            raise HTTPException(422, {"ok": False, "reason": "bad_weapon_path"})
    if state.passive and not state.passive.startswith("res://"):
        raise HTTPException(422, {"ok": False, "reason": "bad_passive_path"})
    for path in state.passives:
        if not path.startswith("res://") or len(path) > MAX_PATH_LEN:
            raise HTTPException(422, {"ok": False, "reason": "bad_passive_path"})


def _mode_columns(mode: str) -> tuple[str, str]:
    """(колонка текущего счёта, колонка рекорда) для режима.

    mode приходит из фиксированного кортежа GAME_MODES, поэтому подстановка
    в SQL безопасна.
    """
    if mode not in GAME_MODES:
        raise HTTPException(400, {"ok": False, "reason": "mode_must_be_pve_or_pvp"})
    return (f"{mode}_current", f"{mode}_best")


def _check_rate_limit(player_id: str) -> None:
    now = time.monotonic()
    with _rate_lock:
        window = _request_times[player_id]
        while window and now - window[0] > RATE_WINDOW_SECONDS:
            window.popleft()
        if len(window) >= RATE_MAX_REQUESTS:
            raise HTTPException(
                status_code=429,
                detail={"ok": False, "reason": "rate_limit_exceeded"},
            )
        window.append(now)


def _rank(conn: sqlite3.Connection, column: str, score: int) -> int:
    row = conn.execute(
        f"SELECT COUNT(*) FROM players WHERE {column} > ?", (score,)
    ).fetchone()
    return int(row[0]) + 1


@app.get("/")
def health() -> dict:
    with _db() as conn:
        total = conn.execute("SELECT COUNT(*) FROM players").fetchone()[0]
    return {"ok": True, "service": "terminal-rogue-leaderboard", "players": total}


@app.post("/run/commit")
async def run_commit(request: Request) -> dict:
    raw_body = await request.body()
    _verify_signature(request, raw_body)
    payload: RunCommitIn = _parse_json(RunCommitIn, raw_body)
    _check_rate_limit(payload.player_id)
    _validate_paths(payload.state)
    current_col, best_col = _mode_columns(payload.mode)

    total = sum(delta.amount for delta in payload.deltas)
    if total > MAX_COMMIT_POINTS:
        raise HTTPException(422, {"ok": False, "reason": "batch_too_large"})
    weapons_json = json.dumps(list(payload.state.weapons))
    passives = list(payload.state.passives)
    if not passives and payload.state.passive:
        passives = [payload.state.passive]
    passives_json = json.dumps(passives)
    health = float(payload.state.health)
    now = int(time.time())

    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT score FROM runs WHERE player_id = ? AND mode = ?",
                (payload.player_id, payload.mode),
            ).fetchone()
            run_score = (int(row[0]) if row is not None else 0) + total
            if run_score > MAX_SCORE:
                run_score = MAX_SCORE
            conn.execute(
                """
                INSERT INTO runs (player_id, mode, score, health, weapons, passive, room, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(player_id, mode) DO UPDATE SET
                    score = excluded.score,
                    health = excluded.health,
                    weapons = excluded.weapons,
                    passive = excluded.passive,
                    room = excluded.room,
                    updated_at = excluded.updated_at
                """,
                (payload.player_id, payload.mode, run_score, health, weapons_json,
                 passives_json, int(payload.state.room), now),
            )
            conn.execute(
                f"""
                INSERT INTO players (player_id, name, {current_col}, {best_col}, updated_at)
                VALUES (?, 'Player', ?, ?, ?)
                ON CONFLICT(player_id) DO UPDATE SET
                    {current_col} = excluded.{current_col},
                    {best_col} = MAX({best_col}, excluded.{best_col}),
                    updated_at = excluded.updated_at
                """,
                (payload.player_id, run_score, run_score, now),
            )
            best = int(
                conn.execute(
                    f"SELECT {best_col} FROM players WHERE player_id = ?",
                    (payload.player_id,),
                ).fetchone()[0]
            )
            rank = _rank(conn, best_col, best)

    return {
        "ok": True,
        "mode": payload.mode,
        "committed": total,
        "current": run_score,
        "best": best,
        "rank": rank,
    }


@app.post("/run/discard")
async def run_discard(request: Request) -> dict:
    raw_body = await request.body()
    _verify_signature(request, raw_body)
    payload: RunDiscardIn = _parse_json(RunDiscardIn, raw_body)
    _check_rate_limit(payload.player_id)
    current_col, _ = _mode_columns(payload.mode)
    with _db_lock:
        with _db() as conn:
            conn.execute(
                "DELETE FROM runs WHERE player_id = ? AND mode = ?",
                (payload.player_id, payload.mode),
            )
            conn.execute(
                f"UPDATE players SET {current_col} = 0, updated_at = ? WHERE player_id = ?",
                (int(time.time()), payload.player_id),
            )
    return {"ok": True, "mode": payload.mode, "current": 0}


@app.get("/run/state")
async def run_state(
    request: Request,
    player_id: str = Query(min_length=6, max_length=64),
    mode: str = Query(default="pve", max_length=8),
) -> dict:
    _verify_signature(request, b"")
    _mode_columns(mode)
    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT score, health, weapons, passive, room FROM runs"
                " WHERE player_id = ? AND mode = ?",
                (player_id, mode),
            ).fetchone()
    if row is None:
        raise HTTPException(404, {"ok": False, "reason": "no_run"})
    try:
        passives = json.loads(row[3])
        if not isinstance(passives, list):
            passives = []
    except Exception:
        passives = []
    # Наследие схемы с одним passive (строкой): пустой список "[]" — не пассив.
    legacy_passive = str(row[3])
    if not passives and legacy_passive and legacy_passive != "[]":
        passives = [legacy_passive]
    return {
        "ok": True,
        "player_id": player_id,
        "mode": mode,
        "score": int(row[0]),
        "health": float(row[1]),
        "weapons": json.loads(row[2]),
        "passives": passives,
        "passive": passives[0] if passives else "",
        "room": int(row[4]),
    }


@app.post("/name")
async def post_name(request: Request) -> dict:
    """Update ONLY the nickname (scores are untouched).

    If the player is unknown to the server, a record with zero score is
    created so the leaderboard immediately knows the name.
    """
    raw_body = await request.body()
    _verify_signature(request, raw_body)
    payload: NameIn = _parse_json(NameIn, raw_body)
    _check_rate_limit(payload.player_id)
    name = _sanitize_name(payload.name)
    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT 1 FROM players WHERE player_id = ?", (payload.player_id,)
            ).fetchone()
            if row is None:
                conn.execute(
                    "INSERT INTO players (player_id, name, updated_at)"
                    " VALUES (?, ?, ?)",
                    (payload.player_id, name, int(time.time())),
                )
            else:
                conn.execute(
                    "UPDATE players SET name = ?, updated_at = ? WHERE player_id = ?",
                    (name, int(time.time()), payload.player_id),
                )
    return {"ok": True, "name": name}


@app.get("/player")
async def get_player(request: Request, player_id: str = Query(min_length=6, max_length=64)) -> dict:
    _verify_signature(request, b"")
    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT name, pve_current, pve_best, pvp_current, pvp_best"
                " FROM players WHERE player_id = ?",
                (player_id,),
            ).fetchone()
    if row is None:
        raise HTTPException(404, {"ok": False, "reason": "unknown_player"})
    return {
        "ok": True,
        "player_id": player_id,
        "name": row[0],
        "modes": {
            "pve": {"current": int(row[1]), "best": int(row[2])},
            "pvp": {"current": int(row[3]), "best": int(row[4])},
        },
    }


@app.get("/leaderboard")
async def leaderboard(
    request: Request,
    mode: str = Query(default="pve", max_length=8),
    limit: int = Query(default=25, ge=1, le=MAX_LIMIT),
    player_id: str | None = Query(default=None),
) -> dict:
    _verify_signature(request, b"")
    current_col, best_col = _mode_columns(mode)

    with _db_lock:
        with _db() as conn:
            rows = conn.execute(
                f"SELECT player_id, name, {current_col}, {best_col} FROM players"
                f" ORDER BY {best_col} DESC, updated_at ASC LIMIT ?",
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
                    f"SELECT name, {current_col}, {best_col} FROM players"
                    f" WHERE player_id = ?",
                    (player_id,),
                ).fetchone()
                if row:
                    you = {
                        "rank": _rank(conn, best_col, int(row[2])),
                        "name": row[0],
                        "score": int(row[1]),
                        "best": int(row[2]),
                    }

    return {"mode": mode, "entries": entries, "you": you}


if __name__ == "__main__":
    import os

    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=int(os.environ.get("TERMINAL_ROGUE_PORT", "8000")))
