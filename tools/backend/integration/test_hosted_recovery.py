"""Restore a private hosted cohort to a second database and exercise pool recovery after an outage."""

import asyncio
import re
import secrets
import subprocess
from contextlib import asynccontextmanager, contextmanager
from pathlib import Path

from test_hosted import drain_log, probe, sql
from test_postgres import BACKEND, cluster
from test_recovery import PROTOCOL, call, request_id


@asynccontextmanager
async def hosted(settings, name="postgres", stage=BACKEND / "target/stage", *, pool_size=8):
    url = settings["TRACEN_TEST_PG_URL"].rsplit("/", 1)[0] + "/" + name
    env = dict(settings, TRACEN_BIND="127.0.0.1", TRACEN_PORT="0", TRACEN_POOL_SIZE=str(pool_size),
               TRACEN_PG_URL=url, TRACEN_PG_USER="tracen_test", TRACEN_DIAGNOSTICS="true",
               TRACEN_PG_PASSWORD=settings["TRACEN_TEST_PG_PASSWORD"])
    java = Path(env["JAVA_HOME"]) / "bin/java" if env.get("JAVA_HOME") else "java"
    process = await asyncio.create_subprocess_exec(
        java, "-XX:ActiveProcessorCount=4", "-cp", str(stage / "lib/*"), "services.system.Server", "--hosted",
        cwd=BACKEND, env=env, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT)
    logs = None
    try:
        while line := await asyncio.wait_for(process.stdout.readline(), 30):
            if match := re.search(rb"Tracen ready on 127.0.0.1 port (\d+)", line):
                logs = asyncio.create_task(drain_log(process.stdout))
                port = int(match[1])
                assert probe(port, "/ready") == {"ready": True}
                yield port
                return
        raise RuntimeError("Private rehearsal server failed to start")
    finally:
        if process.returncode is None:
            process.terminate()
            await asyncio.wait_for(process.wait(), 32)
        if logs is not None:
            await logs


@contextmanager
def outage(settings, folder):
    # The only cluster this helper controls was created inside the enclosing TemporaryDirectory.
    data = folder / "cluster"
    assert data.is_dir() and folder.name.startswith("tracen-pg-")
    port = settings["TRACEN_TEST_PG_URL"].split(":")[-1].split("/")[0]
    command = ["pg_ctl", "-w", "-D", str(data)]
    subprocess.run([*command, "-m", "fast", "stop"], check=True)
    try:
        yield
    finally:
        opts = f"-c unix_socket_directories='' -h 127.0.0.1 -p {int(port)}"
        subprocess.run([*command, "-l", folder / "log", "-o", opts, "start"], check=True)


def restore(settings, folder):
    # The server has exited. Keep the source database, create a fresh restore destination.
    assert sql(settings, "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'tracen'") == "0"
    port = settings["TRACEN_TEST_PG_URL"].split(":")[-1].split("/")[0]
    env = dict(settings, PGHOST="127.0.0.1", PGPORT=port, PGUSER="tracen_test",
               PGPASSWORD=settings["TRACEN_TEST_PG_PASSWORD"])
    backup = folder / "rehearsal.dump"
    subprocess.run(["pg_dump", "-Fc", "-d", "postgres", "-f", backup], check=True, env=env)
    subprocess.run(["createdb", "restored"], check=True, env=env)
    subprocess.run(["pg_restore", "-e", "--single-transaction", "-d", "restored", backup], check=True, env=env)


async def check(settings, folder):
    players = []
    async with hosted(settings) as port:
        for i, profile in enumerate([100101, 100201, 112001]):
            credentials = {"name": f"cohort-{i}", "secret": secrets.token_hex(24), "register": True}
            login = call(port, "signin", credentials)
            token = login["token"]
            start = {"profileId": profile, "requestId": request_id(login)}
            if i == 0:
                rest_id = request_id(login)
            before = call(port, "startcareer", start, token)
            assert len(before["runners"]) == 37
            players.append((token, start, before))
        token, start, before = players[0]
        identity = {"careerId": before["careerId"]}
        command = dict(identity, expectedRevision=before["revision"], requestId=rest_id)
        with outage(settings, folder):
            assert not probe(port, "/ready")
            assert probe(port, "/health") == {"protocol": PROTOCOL, "local": False}
            try:
                call(port, "rest", command, token)
            except RuntimeError as error:
                assert error.args[0]["code"] == "Busy", error
            else:
                raise AssertionError("An offline server reported a committed turn")
        for _ in range(12):
            if probe(port, "/ready").get("ready"):
                break
            await asyncio.sleep(.15)
        else:
            raise AssertionError("Pool failed to recover after PostgreSQL became available")
        assert call(port, "resumecareer", identity, token) == before
        accepted = call(port, "rest", command, token)
        assert len(accepted["actions"]) == 37
        after = call(port, "resumecareer", identity, token)
        assert after["turn"] == 2 and after["revision"] == 1
        stats = probe(port, "/diagnostics")
        assert stats["restErrorBusy"] == 1 and stats["timeouts"] >= 1
        print("Readiness dropped, health stayed up, no false commit. Pool recovered and the retry advanced once.")
    assert sql(settings, "SELECT count(*) FROM command_receipts WHERE format = 1 AND created_ms > 0 "
                         "AND operation IN ('startcareer','rest')") == "4"
    restore(settings, folder)
    async with hosted(settings, "restored") as port:
        for i, (session, request, original) in enumerate(players):
            assert call(port, "startcareer", request, session) == original
            assert len(call(port, "listcareers", {}, session)["careers"]) == 1
            state = call(port, "resumecareer", {"careerId": original["careerId"]}, session)
            assert state == (original if i else after)
        assert call(port, "rest", command, token) == accepted
        assert call(port, "resumecareer", identity, token) == after
    print("Restored all three private accounts, 111 individual runners and four receipts to a new database.")


if __name__ == "__main__":
    with cluster() as (env, root):
        asyncio.run(check(env, root))
