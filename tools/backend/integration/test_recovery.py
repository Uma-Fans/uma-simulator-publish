"""Force an interrupted SQLite commit in a disposable career, then restart and replay it."""

import asyncio
import base64
import http.client
import json
import os
import secrets
import sqlite3
import tempfile
from contextlib import asynccontextmanager, closing
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[3] / "backend"


PROTOCOL = 3


def request_id(login):
    return f"{login['issueDay']}.{secrets.token_hex(16)}"


def call(port, route, body, token="", *, protocol=PROTOCOL):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    with closing(http.client.HTTPConnection("127.0.0.1", port, timeout=12)) as channel:
        channel.request("POST", f"/api/v{protocol}/" + route, json.dumps(body), headers)
        reply = channel.getresponse()
        data = json.loads(reply.read())
        if reply.status != 200:
            raise RuntimeError(data)
        return data


@asynccontextmanager
async def server(root, stage=BACKEND / "target/stage"):
    instance = secrets.token_hex(16)
    ready = root / f"launch-{instance}.json"
    java = Path(os.environ["JAVA_HOME"]) / "bin/java" if os.getenv("JAVA_HOME") else "java"
    child = await asyncio.create_subprocess_exec(
        java, "-XX:ActiveProcessorCount=4", "-cp", str(stage / "lib/*"), "services.system.Server",
        "--local", "--dir64", base64.b64encode(str(root).encode()).decode("ascii"),
        "--instance", instance, "--parent", str(os.getpid()), cwd=BACKEND)
    try:
        for _ in range(300):
            if ready.is_file():
                break
            if child.returncode is not None:
                raise RuntimeError("Local test JVM quit before startup")
            await asyncio.sleep(0.1)
        launch_data = json.loads(ready.read_bytes())
        ready.unlink()
        if launch_data.get("incompatible"):
            assert set(launch_data) == {"pid", "incompatible"} and launch_data["pid"] == child.pid
            assert await asyncio.wait_for(child.wait(), 8)
            raise ValueError(launch_data["incompatible"])
        port = launch_data["port"]
        assert launch_data["pid"] == child.pid
        yield child, port, launch_data["key"]
    finally:
        if child.returncode is None:
            ready.with_suffix(".json.stop").touch()
            try:
                await asyncio.wait_for(child.wait(), 9)
            except asyncio.TimeoutError:
                child.kill()
                await child.wait()
                raise


@asynccontextmanager
async def launch(root):
    async with server(root) as (child, port, secret):
        login = call(port, "signin", {"name": "local", "secret": secret, "register": False})
        assert login["local"] and login["protocol"] == PROTOCOL and 0 < login["dayRemainingMs"] <= 86400000
        yield child, port, login


async def test(root):
    async with launch(root) as (child, port, login):
        token = login["token"]
        before = call(port, "startcareer", {"profileId": 100101, "requestId": request_id(login)}, token)
        identity = {"careerId": before["careerId"]}
        command = dict(identity, expectedRevision=before["revision"], requestId=request_id(login))
        # The reader prevents an exclusive commit, while SQLite can still journal changed pages.
        # It never queries or mutates business rows. Only the subprocess we started is stopped.
        with closing(sqlite3.connect(root / "careers.sqlite")) as reader:
            reader.execute("BEGIN")
            reader.execute("SELECT count(*) FROM sqlite_master").fetchone()
            journal = root / "careers.sqlite-journal"
            pending = asyncio.create_task(asyncio.to_thread(call, port, "rest", command, token))
            try:
                for _ in range(500):
                    if journal.is_file() and journal.stat().st_size > 512:
                        break
                    if pending.done():
                        raise RuntimeError("Writer did not wait for the test reader")
                    await asyncio.sleep(0.01)
                else:
                    raise RuntimeError("No SQLite write detected")
                child.kill()
                await child.wait()
            finally:
                reader.rollback()
                result = await asyncio.gather(pending, return_exceptions=True)
            assert isinstance(result[0], (OSError, http.client.HTTPException))
    async with launch(root) as (_, port, login):
        token = login["token"]
        assert call(port, "resumecareer", identity, token) == before
        accepted = call(port, "rest", command, token)
        assert len(accepted["actions"]) == 37
    async with launch(root) as (_, port, login):
        token = login["token"]
        assert call(port, "rest", command, token) == accepted
        after = call(port, "resumecareer", identity, token)
        assert after["turn"] == 2 and after["revision"] == 1 and after["latest"] == accepted
        print("Interrupted SQLite commit rolled back. Two restarts and one turn settled for 37 runners.")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="tracen recovery ") as directory:
        asyncio.run(test(Path(directory)))
