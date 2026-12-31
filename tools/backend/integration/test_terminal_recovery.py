"""Exercise a real Godot stream across a failed settlement, cold backups and two JVM restarts."""

import asyncio
import gzip
import hashlib
import json
import os
import sqlite3
import tempfile
from contextlib import closing
from pathlib import Path

from test_recovery import BACKEND, PROTOCOL, call, launch

FIXTURE = BACKEND / "src/test/resources/current"


def backup(source, destination):
    # Only after the child and all test writers have stopped. Never replace a newer database.
    destination.parent.mkdir(exist_ok=False)
    with (
        closing(sqlite3.connect(source.as_uri() + "?mode=ro", uri=True)) as reader,
        closing(sqlite3.connect(destination)) as writer,
    ):
        reader.backup(writer)
        assert writer.execute("PRAGMA integrity_check").fetchone() == ("ok",)
        assert not writer.execute("PRAGMA foreign_key_check").fetchall()


async def stream(port, token, view, mode):
    a = view["race"]
    godot = await asyncio.create_subprocess_exec(
        os.getenv("GODOT", "godot"), "--headless", "--path", BACKEND.parent,
        "--script", "res://tools/backend/service/check_terminal.gd", "--", str(port), view["careerId"],
        a["attemptId"], a["pathVersion"], str(a["tick"]), mode,
        env=dict(os.environ, TRACEN_TEST_SESSION=token))
    try:
        if await asyncio.wait_for(godot.wait(), 24):
            raise RuntimeError("Unexpected race acknowledgement")
    finally:
        if godot.returncode is None:
            godot.terminate()
            await godot.wait()


async def check(root):
    raw = gzip.decompress((FIXTURE / "saves.sqlite.gz").read_bytes())
    assert hashlib.sha256(raw).hexdigest() == json.loads((FIXTURE / "baseline.json").read_text())["saves"]
    expected = json.loads(gzip.decompress((FIXTURE / "next-turn.json.gz").read_bytes()))
    identity = {"careerId": expected["careerId"]}
    finish = expected["latest"]["race"]["ticks"]
    source = root / "original.sqlite"
    source.write_bytes(raw)
    test = root / "working copy" / "careers.sqlite"
    backup(source, test)
    # Skip the quiet middle portion of the recorded race. No inputs change after tick 242.
    with closing(sqlite3.connect(test)) as db:
        attempt, tick = db.execute("SELECT id,tick FROM race_attempts WHERE status='Pending'").fetchone()
        assert attempt == expected["latest"]["race"]["attemptId"] and tick == 242
        db.execute("UPDATE race_attempts SET tick=? WHERE id=?", (finish - 1, attempt))
        db.execute("UPDATE race_input_chunks SET until_tick=? WHERE attempt_id=?", (finish - 1, attempt))
        rows = db.execute("SELECT request_id,response FROM command_receipts").fetchall()
        request_id, reply = next((key, json.loads(data)) for key, data in rows if "trainee" in json.loads(data))
        profile = next(r["record"]["profileId"] for r in reply["runners"] if r["record"]["runnerId"] == reply["trainee"])
        prior_request = {"profileId": profile, "requestId": request_id}
        db.commit()
    async with launch(test.parent) as (_, port, login):
        token = login["token"]
        view = call(port, "resumecareer", identity, token)
        assert view["race"]["tick"] == finish - 1
        for version, code in [(2, "Incompatible"), (PROTOCOL, "BadRequest")]:
            try:
                call(port, "startcareer", prior_request, token, protocol=version)
            except RuntimeError as error:
                assert error.args[0]["code"] == code
            else:
                raise AssertionError("Retired request accepted")
        with closing(sqlite3.connect(test)) as fault:
            fault.execute("""CREATE TRIGGER fail_once BEFORE UPDATE OF revision ON careers
                BEGIN SELECT RAISE(ABORT,'fixture settlement blocked'); END""")
        await stream(port, token, view, "blocked")
        frozen = call(port, "resumecareer", identity, token)
        assert frozen["race"]["tick"] == finish and dict(frozen, race=view["race"]) == view
    with closing(sqlite3.connect(test)) as db:
        db.execute("DROP TRIGGER fail_once")
        row = db.execute("SELECT status,state_format,last_sequence FROM race_attempts WHERE id=?", (attempt,))
        assert row.fetchone() == ("Pending", 2, 3)
        assert db.execute("SELECT count(*) FROM command_receipts").fetchone() == (len(rows),)
    restored = root / "restored" / "careers.sqlite"
    backup(test, restored)
    async with launch(restored.parent) as (_, port, login):
        token = login["token"]
        assert call(port, "resumecareer", identity, token) == frozen
        await stream(port, token, frozen, "restored")
        assert call(port, "resumecareer", identity, token) == expected
    async with launch(restored.parent) as (_, port, login):
        token = login["token"]
        assert call(port, "resumecareer", identity, token) == expected
        for version, code in [(2, "Incompatible"), (PROTOCOL, "BadRequest")]:
            try:
                call(port, "startcareer", prior_request, token, protocol=version)
            except RuntimeError as error:
                assert error.args[0]["code"] == code
            else:
                raise AssertionError("Retired request accepted")
        assert len(call(port, "listcareers", {}, token)["careers"]) == 4
    with closing(sqlite3.connect(restored)) as db:
        saved = db.execute("SELECT request_id,response FROM command_receipts WHERE issue_day IS NULL").fetchall()
        assert sorted(saved) == sorted(rows)
    assert source.read_bytes() == raw
    print("Restored the exact terminal tick, 37 actions and undated receipts after cold backup. Original intact.")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="tracen-finish-") as directory:
        asyncio.run(check(Path(directory)))
