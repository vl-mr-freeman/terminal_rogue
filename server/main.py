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
persists the name locally.

Run model: the client NEVER sends an absolute score. It accumulates
score deltas locally (one entry per event, so the server sees HOW the
points were earned) and sends the whole batch ONCE per cleared room
together with the actor state that must survive a re-entry:
    POST /run/commit   {player_id, deltas: [{source, amount}],
                        state: {health, weapons, passive, room}}
        -> validates the batch, adds the delta sum to the run's
        current score (players.current_score follows, best_score is
        derived), stores the committed state for later restore.
        `room` is the number of the NEXT room the client will generate,
        so a restored run continues with matching enemy difficulty.
    POST /run/discard  {player_id} -> run died (or was reset): the run
        state is deleted and current_score is zeroed. The all-time
        best_score is kept.
    GET  /run/state    ?player_id  -> the last committed run state
        (404 when there is no run in progress, i.e. fresh start).
    POST /name         {player_id, name}   -> update ONLY the nickname.
    GET  /player       ?player_id          -> profile: name, current,
        best (404 for unknown players).
    GET  /leaderboard  ?mode=current|best&limit&player_id -> top-N plus
        the requesting player's position; every entry carries BOTH
        values: score (latest run) and best (all-time record).

Protection is NOT part of the committed state: it is refilled between
rooms anyway, so persisting it would only enable the "quit at low HP,
come back with a full shield and replay the room" exploit.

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
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS run_state (
            player_id  TEXT PRIMARY KEY,
            score      INTEGER NOT NULL DEFAULT 0,
            health     REAL NOT NULL DEFAULT 0,
            weapons    TEXT NOT NULL DEFAULT '[]',
            passive    TEXT NOT NULL DEFAULT '',
            room       INTEGER NOT NULL DEFAULT 1,
            updated_at INTEGER NOT NULL
        )
        """
    )
    # Migration for databases created before the room column existed.
    try:
        conn.execute("ALTER TABLE run_state ADD COLUMN room INTEGER NOT NULL DEFAULT 1")
    except sqlite3.OperationalError:
        pass
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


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
    deltas: list[DeltaIn] = Field(min_length=1, max_length=MAX_DELTAS)
    state: RunStateIn


class RunDiscardIn(BaseModel):
    player_id: str = Field(min_length=6, max_length=64)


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
                "SELECT score FROM run_state WHERE player_id = ?",
                (payload.player_id,),
            ).fetchone()
            run_score = (int(row[0]) if row is not None else 0) + total
            if run_score > MAX_SCORE:
                run_score = MAX_SCORE
            conn.execute(
                """
                INSERT INTO run_state (player_id, score, health, weapons, passive, room, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(player_id) DO UPDATE SET
                    score = excluded.score,
                    health = excluded.health,
                    weapons = excluded.weapons,
                    passive = excluded.passive,
                    room = excluded.room,
                    updated_at = excluded.updated_at
                """,
                (payload.player_id, run_score, health, weapons_json, passives_json,
                 int(payload.state.room), now),
            )
            conn.execute(
                """
                INSERT INTO players (player_id, name, current_score, best_score, updated_at)
                VALUES (?, 'Player', ?, ?, ?)
                ON CONFLICT(player_id) DO UPDATE SET
                    current_score = excluded.current_score,
                    best_score = MAX(best_score, excluded.best_score),
                    updated_at = excluded.updated_at
                """,
                (payload.player_id, run_score, run_score, now),
            )
            rank_current = _rank(conn, "current_score", run_score)
            rank_best = _rank(conn, "best_score", run_score)
            best = int(
                conn.execute(
                    "SELECT best_score FROM players WHERE player_id = ?",
                    (payload.player_id,),
                ).fetchone()[0]
            )

    return {
        "ok": True,
        "committed": total,
        "current": run_score,
        "best": best,
        "rank_current": rank_current,
        "rank_best": rank_best,
    }


@app.post("/run/discard")
async def run_discard(request: Request) -> dict:
    raw_body = await request.body()
    _verify_signature(request, raw_body)
    payload: RunDiscardIn = _parse_json(RunDiscardIn, raw_body)
    _check_rate_limit(payload.player_id)
    with _db_lock:
        with _db() as conn:
            conn.execute(
                "DELETE FROM run_state WHERE player_id = ?", (payload.player_id,)
            )
            conn.execute(
                "UPDATE players SET current_score = 0, updated_at = ? WHERE player_id = ?",
                (int(time.time()), payload.player_id),
            )
    return {"ok": True, "current": 0}


@app.get("/run/state")
async def run_state(request: Request, player_id: str = Query(min_length=6, max_length=64)) -> dict:
    _verify_signature(request, b"")
    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT score, health, weapons, passive, room FROM run_state WHERE player_id = ?",
                (player_id,),
            ).fetchone()
    if row is None:
        raise HTTPException(404, {"ok": False, "reason": "no_run"})
    try:
        passives = json.loads(row[3])
        if not isinstance(passives, list):
            passives = []
    except Exception:
        passives = []
    if not passives and row[3]:
        passives = [str(row[3])]
    return {
        "ok": True,
        "player_id": player_id,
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


@app.get("/player")
async def get_player(request: Request, player_id: str = Query(min_length=6, max_length=64)) -> dict:
    _verify_signature(request, b"")
    with _db_lock:
        with _db() as conn:
            row = conn.execute(
                "SELECT name, current_score, best_score FROM players WHERE player_id = ?",
                (player_id,),
            ).fetchone()
    if row is None:
        raise HTTPException(404, {"ok": False, "reason": "unknown_player"})
    return {
        "ok": True,
        "player_id": player_id,
        "name": row[0],
        "current": int(row[1]),
        "best": int(row[2]),
    }


@app.get("/leaderboard")
async def leaderboard(
    request: Request,
    mode: str = Query(default="current"),
    limit: int = Query(default=25, ge=1, le=MAX_LIMIT),
    player_id: str | None = Query(default=None),
) -> dict:
    _verify_signature(request, b"")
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
    import os

    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=int(os.environ.get("TERMINAL_ROGUE_PORT", "8000")))
