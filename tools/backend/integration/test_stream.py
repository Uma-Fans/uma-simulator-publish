"""Protocol 3 frame and shutdown checks against disposable loopback services only."""

import asyncio
import base64
import gzip
import http.client
import io
import json
import re
import secrets
import sqlite3
import struct
import sys
import tempfile
from contextlib import AsyncExitStack, asynccontextmanager, closing, redirect_stdout
from pathlib import Path

from test_hosted import check_finishes, probe, sql
from test_hosted_recovery import hosted
from test_postgres import cluster
from test_recovery import BACKEND, PROTOCOL, call, launch, request_id


class Stream:
    def __init__(self, reader, writer):
        self.reader, self.writer = reader, writer
        self.pings = 0
        self.pongs = []

    async def send(self, data, opcode=1, last=True):
        mask = secrets.token_bytes(4)
        size = len(data)
        length = bytes([128 + size]) if size < 126 else struct.pack(">BH", 254, size)
        self.writer.write(bytes([opcode + 128 * last]) + length + mask +
                          bytes(b ^ mask[i % 4] for i, b in enumerate(data)))
        await self.writer.drain()

    async def read(self, closing=False):
        while True:
            tag, size = await self.reader.readexactly(2)
            assert size < 128 and tag in (129, 136, 137, 138)
            if size == 126:
                size = int.from_bytes(await self.reader.readexactly(2), "big")
            data = await self.reader.readexactly(size)
            if tag == 136:
                assert closing, "Unexpected Close"
                return
            if tag == 129:
                message = json.loads(data)
                if not closing:
                    return message
                assert "code" not in message, message
            if tag == 137:
                self.pings += 1
                await self.send(data, 10)
            if tag == 138:
                self.pongs.append(data)

    async def until(self, field, value, timeout=5):
        async def receive():
            while (frame := await self.read()).get(field) != value:
                assert "code" not in frame, frame
            return frame

        return await asyncio.wait_for(receive(), timeout)


@asynccontextmanager
async def connect(port, token, career, race, mode="live"):
    reader, writer = await asyncio.open_connection("127.0.0.1", port)
    try:
        path = f"/api/v{PROTOCOL}/{mode}/{career}/{race['attemptId']}/{race['pathVersion']}"
        key = base64.b64encode(secrets.token_bytes(16)).decode()
        hello = (f"GET {path} HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nAuthorization: Bearer {token}\r\n"
                 "Upgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\n"
                 f"Sec-WebSocket-Key: {key}\r\n\r\n")
        writer.write(hello.encode())
        await writer.drain()
        reply = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), 5)
        assert reply.startswith(b"HTTP/1.1 101"), reply.splitlines()[0]
        yield Stream(reader, writer)
    finally:
        writer.close()
        await writer.wait_closed()


def start(port, name, secret):
    login = call(port, "signin", {"name": name, "secret": secret, "register": True})
    token = login["token"]
    view = call(port, "startcareer", {"profileId": 100101, "requestId": request_id(login)}, token)
    career = view["careerId"]
    race = call(port, "startrace", {"careerId": career, "expectedRevision": view["revision"],
                "requestId": request_id(login), "courseId": 10606, "style": "PaceChaser"}, token)
    return token, career, race


async def check(env, settle=False):
    name, secret = "drain-check", secrets.token_hex(24)
    logs = io.StringIO()
    env = dict(env, TRACEN_LOG_LEVEL="DEBUG")
    async with AsyncExitStack() as sockets:
        sockets.enter_context(redirect_stdout(logs))
        async with hosted(env) as port:
            token, career, race = start(port, name, secret)
            path = f"/api/v{PROTOCOL}/live/{career}/{race['attemptId']}/{race['pathVersion']}"
            with closing(http.client.HTTPConnection("127.0.0.1", port, timeout=3)) as client:
                client.request("GET", path, headers={"Authorization": "Bearer " + token})
                assert client.getresponse().status != 101
            assert probe(port, "/diagnostics")["liveStreams"] == 0
            data = b'{"sequence":1,"pace":0.2,"steering":0,"effort":0.5}'
            # No control may be applied until the whole message passes all bounds.
            invalid = ((), (data.ljust(513),), (data[:5], data[5:].ljust(508)),
                       (b"invalid-", b"control"), (b'"\xff"',), (data[:5], None))
            for pieces in invalid:
                async with connect(port, token, career, race) as malformed:
                    assert "tick" in await malformed.read()
                    if not pieces:
                        # Send a complete masked header and no payload. A body-only bound would hang here.
                        malformed.writer.write(struct.pack(">BBH", 129, 254, 513) + secrets.token_bytes(4))
                        await malformed.writer.drain()
                    for index, part in enumerate(pieces):
                        if part is None:
                            # The incomplete message deadline starts at the first fragment.
                            await asyncio.sleep(1.25)
                            await malformed.send(data[5:9], opcode=0, last=False)
                        else:
                            await malformed.send(part, opcode=int(index == 0), last=index == len(pieces) - 1)
                    timeout = 1.5 if pieces and pieces[-1] is None else 4
                    await malformed.until("code", "BadRequest", timeout=timeout)
                assert probe(port, "/diagnostics")["liveStreams"] == 0
                assert sql(env, "SELECT last_sequence FROM race_attempts WHERE controller IS NULL") == "-1"
            live = await sockets.enter_async_context(connect(port, token, career, race))
            assert "tick" in await live.read()
            async with connect(port, token, career, race) as second:
                await second.until("code", "Busy")
            assert probe(port, "/diagnostics")["liveStreams"] == 1
            await live.send(data.ljust(512))
            await live.until("accepted", 1)
            data = data.replace(b'"sequence":1', b'"sequence":2')
            await live.send(data[:8], last=False)
            await live.send(b"keep-alive", opcode=9)
            await live.send(b"keep-alive", opcode=10)
            await live.send(data[8:].ljust(504), opcode=0)
            seen = await live.until("accepted", 2)
            assert live.pongs == [b"keep-alive"]
            # SIGTERM while a client with a new input is still connected.
        await asyncio.wait_for(live.read(closing=True), 3)
    log = logs.getvalue()
    assert re.search(r"id=\d+ route=signin status=200 durationUs=\d+", log)
    assert len(re.findall(r"id=\d+ route=live status=101 durationUs=\d+", log)) == len(invalid) + 2
    assert log.count("route=live status=501") <= 1  # Only the plain HTTP request may use the fallback.
    elapsed = re.search(r"Drain complete durationMs=(\d+)", log)
    assert elapsed and int(elapsed[1]) >= 700, "Drain completed before the client grace interval"
    assert all(value not in log for value in [name, secret, token, career, race["attemptId"], "invalid-control"])
    data = sql(env, """SELECT tick FROM race_attempts WHERE controller IS NULL AND held_until=0
        AND last_sequence=2 AND tick=(SELECT max(until_tick) FROM race_input_chunks)""")
    assert int(data) >= seen["tick"]
    for restart in range(2):
        async with hosted(env) as port:
            view = call(port, "resumecareer", {"careerId": career}, token)
            assert view["race"]["tick"] == int(data) and view["turn"] == 1
            assert probe(port, "/diagnostics")["liveStreams"] == 0
            if settle and restart == 1:
                async with connect(port, token, career, race) as resumed:
                    frame = await resumed.read()
                    assert frame["accepted"] == 2 and frame["tick"] == int(data)
                    # Manual pace is an input axis. Hold forward to finish the 2,400 m race.
                    while not frame["finished"]:
                        control = {"sequence": frame["tick"] + 3, "pace": 1.0, "steering": 0, "effort": 0.5}
                        await resumed.send(json.dumps(control).encode())
                        frame = await resumed.read()
                    await asyncio.wait_for(resumed.read(closing=True), 3)
                assert probe(port, "/diagnostics")["liveStreams"] == 0
    if settle:
        check_finishes(env, False, fields=1)
        async with hosted(env) as port:
            view = call(port, "resumecareer", {"careerId": career}, token)
            assert view["turn"] == 2 and view["latest"]["race"]["attemptId"] == race["attemptId"]
        check_finishes(env, False, fields=1)
    print("Validated 512-byte input, 513-byte header refusal, fixed fragment deadline, Pong, upgrade and safe logs.")
    print(f"SIGTERM drained through Close in {elapsed[1]} ms, cleared the lease and resumed twice.")


async def long_replay(root):
    fixture = BACKEND / "src/test/resources/current/saves.sqlite.gz"
    path = root / "careers.sqlite"
    path.write_bytes(gzip.decompress(fixture.read_bytes()))

    def saved():
        with closing(sqlite3.connect(path)) as db:
            return db.execute("SELECT career_id,state,tick,result_json FROM race_attempts "
                              "WHERE status='Finished' ORDER BY tick DESC LIMIT 1").fetchone()

    record = saved()
    career, state, tick, _ = record
    assert tick > 60 * 15
    async with (launch(root) as (_, port, login), AsyncExitStack() as sockets):
        def playback():
            return connect(port, login["token"], career, json.loads(state)["setup"], "replay")

        async with playback() as rejected:
            assert "tick" in await rejected.read()
            await rejected.send(b"{}", last=False)
            await rejected.until("code", "BadRequest")
        stream = await sockets.enter_async_context(playback())
        last = await stream.until("finished", True, 130)
        assert last["tick"] == tick and stream.pings >= 2
        # Complete the WebSocket close handshake before dropping the transport.
        close = await asyncio.wait_for(stream.reader.readexactly(2), 4)
        assert close[0] == 136 and close[1] <= 125
        await stream.send(await stream.reader.readexactly(close[1]), opcode=8)
    assert saved() == record
    print(f"Read-only replay reached tick {tick} across the idle timeout with {stream.pings} pings.")


if __name__ == "__main__":
    finish = sys.argv[1:] == ["--settle"]
    if sys.argv[1:] and not finish:
        sys.exit("Use --settle to also finish the interrupted race")
    with cluster() as (settings, _):
        asyncio.run(asyncio.wait_for(check(settings, finish), 310 if finish else 150))
    with tempfile.TemporaryDirectory(prefix="tracen-replay-") as folder:
        asyncio.run(long_replay(Path(folder)))
