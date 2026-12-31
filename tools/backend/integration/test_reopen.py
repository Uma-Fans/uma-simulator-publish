"""Promote a verified schema 6 copy, replay current workouts and refuse incompatible copies."""

import argparse
import asyncio
import gzip
import hashlib
import http.client
import json
import sqlite3
import tempfile
import time
from contextlib import closing
from pathlib import Path

from test_recovery import BACKEND, PROTOCOL, call, launch, server

FIXTURES = BACKEND / "src/test/resources/current"


def read_save(path):
    with closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)) as db:
        assert db.execute("PRAGMA integrity_check").fetchone() == ("ok",)
        assert not db.execute("PRAGMA foreign_key_check").fetchall()
        version = db.execute("SELECT MAX(version) FROM schema_history").fetchone()[0]
        where = " WHERE issue_day IS NULL"
        receipts = db.execute("SELECT owner_id,request_id,fingerprint,response,operation,format,created_ms "
                              "FROM command_receipts" + where + " ORDER BY request_id").fetchall()
        workouts = dict(db.execute("SELECT career_id,state FROM training_sessions"))
        pending = db.execute("SELECT id,state FROM race_attempts WHERE status='Pending'").fetchall()
        return version, receipts, workouts, pending


def retired_requests(port, secret):
    # Reject retired HTTP and WebSocket paths before authenticating with the new server.
    login = {"name": "local", "secret": secret, "register": False}
    for method, path in [("POST", "signin"), ("POST", "startcareer"), ("GET", "live/c/a/v"), ("GET", "replay/c/a/v")]:
        with closing(http.client.HTTPConnection("127.0.0.1", port, timeout=8)) as conn:
            body = json.dumps(login) if method == "POST" else None
            conn.request(method, "/api/v2/" + path, body, {"Content-Type": "application/json"})
            reply = conn.getresponse()
            assert reply.status == 409 and json.loads(reply.read())["code"] == "Incompatible"


async def play(godot, *args):
    child = await asyncio.create_subprocess_exec(
        godot, "--headless", "--path", BACKEND.parent, "--script",
        "res://tools/backend/service/check_reopen.gd", "--", *args)
    try:
        if await asyncio.wait_for(child.wait(), 240):
            raise RuntimeError("Godot upgrade check failed")
    finally:
        if child.returncode is None:
            child.terminate()
            await child.wait()


async def check(root, godot):
    raw = gzip.decompress((FIXTURES / "workouts.sqlite.gz").read_bytes())
    assert hashlib.sha256(raw).hexdigest() == json.loads((FIXTURES / "baseline.json").read_text())["workouts"]
    path = root / "careers.sqlite"
    for sql in ("UPDATE race_attempts SET state_format=1", "UPDATE training_sessions SET state='{}'",
                "UPDATE schema_history SET version=99 WHERE version=6", "DROP TABLE schema_history"):
        path.write_bytes(raw)
        with closing(sqlite3.connect(path)) as db:
            db.execute(sql)
            db.commit()
        damaged = path.read_bytes()
        try:
            async with server(root):
                raise AssertionError("Accepted unsupported save")
        except ValueError as error:
            assert str(error).startswith("Incompatible save.") and "Keep the original." in str(error)
            assert ("newer release" if "99" in sql else "backup") in str(error)
            assert "M14" not in str(error)
        assert path.read_bytes() == damaged
    path.write_bytes(raw)
    version, receipts, workouts, pending = read_save(path)
    assert (version, len(receipts), len(workouts), len(pending)) == (6, 19, 6, 1)
    async with server(root) as (_, port, secret):
        retired_requests(port, secret)
        login = call(port, "signin", {"name": "local", "secret": secret, "register": False})
        assert login["protocol"] == PROTOCOL
        for career_id, state in workouts.items():
            view = call(port, "resumecareer", {"careerId": career_id}, login["token"])
            saved, live = json.loads(state), view["session"]
            assert live["progress"] == len(saved["samples"]) and live["targets"] == saved["targets"]
            assert view["turn"] == 1 and len(view["runners"]) == 37
    assert read_save(path) == (7, receipts, workouts, pending)
    print("Refused four incompatible copies. Schema 7 retained 19 receipts, six workouts and a pending race.")
    if godot:
        # Allow CI runners with a clock before the recording to play this scratch copy.
        with closing(sqlite3.connect(path)) as db:
            for career_id, state in workouts.items():
                old = json.loads(state)
                if old["started"] > time.time_ns() // 1_000_000 - 120_000:
                    old["started"] = time.time_ns() // 1_000_000 - 120_000
                    db.execute("UPDATE training_sessions SET state=? WHERE career_id=?", (json.dumps(old), career_id))
            db.commit()
        (root / "reopen-test-only").touch()
        await play(godot, str(root))
        _, preserved, saved, race = read_save(path)
        assert preserved == receipts and race == pending
        async with launch(root) as (_, port, login):
            assert len(call(port, "listcareers", {}, login["token"])["careers"]) == 7
            for career_id, state in workouts.items():
                old, new = json.loads(state), json.loads(saved[career_id])
                for key in ("id", "seed", "risks", "answers", "participants", "priorGrades", "layoutVersion"):
                    assert new[key] == old[key]
                assert new["version"] == 3
                view = call(port, "resumecareer", {"careerId": career_id}, login["token"])
                assert view["turn"] == 2 and len(view["latest"]["actions"]) == 37
                if old["mode"] == "Manual":
                    assert len(new["samples"]) == 5 and all(s["objectId"] for s in new["samples"])
                    assert new["samples"][0] == old["samples"][0]
                    expected = 0 if old["activity"] == "Study" else 1
                    assert view["latest"]["workout"]["splits"][0]["grade"] == expected
        print("All 6 saved workouts reopened with original participants, seed and evidence.")
    assert gzip.decompress((FIXTURES / "workouts.sqlite.gz").read_bytes()) == raw


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", help="Also complete all six saved workouts on campus")
    with tempfile.TemporaryDirectory(prefix="tracen-reopen-") as directory:
        asyncio.run(check(Path(directory).resolve(), parser.parse_args().godot))
