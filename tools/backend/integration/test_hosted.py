"""Test a real hosted server, isolated PostgreSQL and Godot over a loopback TLS reverse proxy."""

import asyncio
import http.client
import json
import os
import re
import ssl
import subprocess
import sys
from pathlib import Path

from test_postgres import BACKEND, cluster
from test_recovery import PROTOCOL


async def rss(pid):
    """Sample only the staged server process. Units from macOS/Linux ps are KiB."""
    samples = []
    while True:
        await asyncio.sleep(0.25)
        stat = await asyncio.create_subprocess_exec(
            "ps", "-o", "rss=", "-p", str(pid), stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT)
        value = (await stat.communicate())[0].strip()
        if value.isdigit():
            samples.append(int(value))
        if len(samples) % 16 == 0 and samples:
            print(f"Server RSS {samples[-1]/1024:.1f} MiB, peak {max(samples)/1024:.1f} MiB", flush=True)


def certificate(root):
    key, cert = root / "key.pem", root / "localhost.pem"
    subprocess.run([
        "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
        "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost,IP:127.0.0.1",
        "-keyout", key, "-out", cert,
    ], check=True, stderr=subprocess.PIPE)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)
    return context, cert


def sql(env, statement, database="postgres"):
    # Only called with settings from the loopback cluster created by this script.
    port = env["TRACEN_TEST_PG_URL"].split(":")[-1].split("/")[0]
    return subprocess.check_output(
        ["psql", "-XAtq", "-v", "ON_ERROR_STOP=1", "-h", "127.0.0.1", "-p", port,
         "-U", "tracen_test", "-d", database, "-c", statement],
        env=dict(env, PGPASSWORD=env["TRACEN_TEST_PG_PASSWORD"]), text=True).strip()


def probe(port, path):
    client = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
    try:
        client.request("GET", path)
        result = client.getresponse()
        return json.loads(result.read()) if result.status == 200 else {}
    finally:
        client.close()


async def seed_backlog(env):
    # Only the disposable load cluster. Start after the first race so initial maintenance is over.
    for _ in range(60):
        if await asyncio.to_thread(sql, env, "SELECT 1 FROM race_attempts LIMIT 1") == "1":
            break
        await asyncio.sleep(0.5)
    else:
        raise RuntimeError("No load fixtures for the backlog rehearsal")
    await asyncio.to_thread(sql, env, """BEGIN;
        INSERT INTO command_receipts(owner_id,request_id,fingerprint,response,issue_day)
        SELECT owner_id, '1.' || lpad(i::text,32,'0'),'cleanup','{}',1
        FROM (SELECT owner_id FROM careers LIMIT 1) f, generate_series(1,5003) i;
        INSERT INTO sessions(user_id,token_hash,expires)
        SELECT owner_id, 'expired-' || i::text, 0
        FROM (SELECT owner_id FROM careers LIMIT 1) f, generate_series(1,5003) i;
        COMMIT""")
    print("Seeded 5003 expired receipts and sessions during race setup", flush=True)


def check_finishes(env, soak, fields=24):
    # A missing interval and an overlapping one can cancel in sum(until_tick - from_tick).
    # Check each adjacent pair and both parts of the attempt key after the server has exited.
    counts = sql(env, """WITH segments AS (
        SELECT career_id, attempt_id, from_tick, until_tick,
            lag(until_tick, 1, 0) OVER (PARTITION BY career_id, attempt_id ORDER BY from_tick) AS prior
        FROM race_input_chunks
    ), coverage AS (
        SELECT career_id, attempt_id, bool_and(prior = from_tick) AS contiguous, max(until_tick) AS last_tick
        FROM segments GROUP BY career_id, attempt_id
    )
    SELECT count(*), count(DISTINCT a.career_id), count(*) FILTER (WHERE
        a.status = 'Finished' AND c.turn_no = 2 AND c.revision = 2 AND p.contiguous AND p.last_tick = a.tick
        AND a.controller IS NULL AND a.held_until = 0
        AND a.result_json::jsonb->>'attemptId' = a.id AND (a.result_json::jsonb->>'ticks')::int = a.tick
        AND c.state::jsonb #>> '{latest,race,attemptId}' = a.id
        AND (SELECT count(*) FROM runners r WHERE r.career_id = a.career_id) = 37
        AND (SELECT count(*) FROM skill_books b WHERE b.career_id = a.career_id) = 37)
    FROM race_attempts a JOIN careers c ON c.id = a.career_id
    LEFT JOIN coverage p ON p.career_id = a.career_id AND p.attempt_id = a.id""")
    total, careers, valid = map(int, counts.split("|"))
    expected = total > 0 and total % 12 == 0 if soak else total == fields
    if not expected or total != careers or valid != total:
        raise RuntimeError(f"Incomplete races, turns, rosters or checkpoint coverage: {counts}")
    print(f"Verified {total} distinct turns with continuous checkpoints, 37 runners and 37 skill books each.")


def report(env, root):
    opened = peak = admin = 0
    active = set()
    for line in (root / "log").read_text().splitlines():
        match = re.search(r"\[(\d+)\]", line)
        if not match:
            continue
        pid = match[1]
        if "connection authorized:" in line and "application_name=psql" in line:
            admin += 1
        elif "connection authorized:" in line:
            opened += 1
            active.add(pid)
            peak = max(peak, len(active))
        if "disconnection:" in line:
            active.discard(pid)
    print(f"Database application sessions: opened {opened}, peak {peak}, remaining {len(active)}")
    print(f"Administrative opens through server shutdown: {admin}")
    print("SQL calls, rows, WAL bytes:", sql(env,
        "SELECT sum(calls),sum(rows),sum(wal_bytes) FROM pg_stat_statements"))
    print("Attempts by status, count and tick range:", sql(env,
        "SELECT status,count(*),min(tick),max(tick) FROM race_attempts GROUP BY status"))
    print("Receipts, payload bytes:", sql(env,
        "SELECT count(*),sum(octet_length(response)) FROM command_receipts"))
    if "--soak" in sys.argv:
        # An extra background login must not hide a missing controller session.
        retained = sql(env, """SELECT count(*),count(DISTINCT user_id) FILTER (WHERE user_id IN (
            SELECT c.owner_id FROM careers c JOIN race_attempts a ON a.career_id = c.id)) FROM sessions""")
        print("Remaining sessions, distinct race owners signed in:", retained)
    if sql(env, "SELECT to_regclass('race_input_chunks') IS NOT NULL") == "t":
        print("Input ranges, ticks covered, payload bytes:", sql(env,
            "SELECT count(*),sum(until_tick-from_tick),sum(octet_length(inputs)) FROM race_input_chunks"))
        if {"--full", "--soak", "--backlog"} & set(sys.argv):
            check_finishes(env, "--soak" in sys.argv)
    elif env.get("TRACEN_EXPECT_POOL"):
        raise RuntimeError("Missing race checkpoint table")
    if "--soak" in sys.argv and retained != "12|12":
        raise RuntimeError("Expected only the twelve controller sessions after background sign-outs")
    if env.get("TRACEN_EXPECT_POOL") and (peak > int(env["TRACEN_EXPECT_POOL"]) or peak == 0 or active or
                                          ("--soak" not in sys.argv and opened != peak)):
        raise RuntimeError("Hosted session limit or shutdown check failed")


async def drain_log(output):
    async for line in output:
        print(line.decode(errors="replace").rstrip(), flush=True)


async def serve(env, root):
    context, cert = certificate(root)
    soak = "--soak" in sys.argv
    backlog = "--backlog" in sys.argv
    full = "--full" in sys.argv or soak or backlog
    load = "--load" in sys.argv or full
    if load:
        sql(env, "CREATE EXTENSION pg_stat_statements")
        env["TRACEN_DIAGNOSTICS"] = "true"
    env.update(TRACEN_PG_URL=env["TRACEN_TEST_PG_URL"], TRACEN_PG_USER="tracen_test",
               TRACEN_PG_PASSWORD=env["TRACEN_TEST_PG_PASSWORD"], TRACEN_BIND="127.0.0.1", TRACEN_PORT="0")
    java = Path(env["JAVA_HOME"]) / "bin/java" if env.get("JAVA_HOME") else "java"
    stage = Path(env.get("TRACEN_TEST_STAGE", BACKEND / "target/stage"))
    server = await asyncio.create_subprocess_exec(
        java, "-XX:ActiveProcessorCount=4", *(["-Xmx512m"] if soak else []), "-cp", str(stage / "lib/*"),
        "services.system.Server", "--hosted", env=env, cwd=BACKEND, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT)
    logs = None
    try:
        while line := await asyncio.wait_for(server.stdout.readline(), 30):
            if match := re.search(rb"Tracen ready on 127.0.0.1 port (\d+)", line):
                logs = asyncio.create_task(drain_log(server.stdout))
                port = int(match[1])
                break
        else:
            raise RuntimeError("Hosted server failed to start")

        disturbed = "--link" in sys.argv
        training = "--training" in sys.argv
        target = b"checkpointtraining" if training else b"startcareer"

        async def pipe(reader, writer):
            n = 0
            while chunk := await reader.read(65536):
                if disturbed:
                    # Each direction follows the same deterministic sequence. Briefly stall
                    # the stream without modifying messages or the machine's network settings.
                    delay = (0.035, 0.060, 0.042, 0.054)[n % 4]
                    await asyncio.sleep(delay + (0.25 if n == 24 else 0))
                    n += 1
                writer.write(chunk)
                await writer.drain()

        drop_reply = not load and not disturbed
        dropped = False

        async def proxy(client, outgoing):
            nonlocal dropped
            incoming, upstream = await asyncio.open_connection("127.0.0.1", port)
            if drop_reply and not dropped:
                line = await client.readline()
                upstream.write(line)
                if line.startswith(f"POST /api/v{PROTOCOL}/".encode() + target + b" "):
                    dropped = True
                    relay = asyncio.create_task(pipe(client, upstream))
                    try:
                        # Wait until Scala has committed, then withhold its successful response.
                        response = await asyncio.wait_for(incoming.readline(), 18)
                        if b" 200 " not in response:
                            raise RuntimeError("Unexpected response during receipt test")
                        print("Dropped one committed", target.decode(), "response", flush=True)
                    finally:
                        relay.cancel()
                        await asyncio.gather(relay, return_exceptions=True)
                        upstream.close()
                        outgoing.close()
                    return
            tasks = [asyncio.create_task(pipe(client, upstream)), asyncio.create_task(pipe(incoming, outgoing))]
            try:
                await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
            finally:
                for task in tasks:
                    task.cancel()
                await asyncio.gather(*tasks, return_exceptions=True)
                upstream.close()
                outgoing.close()

        async with await asyncio.start_server(proxy, "127.0.0.1", 0, ssl=context) as listener:
            endpoint = f"https://127.0.0.1:{listener.sockets[0].getsockname()[1]}"
            if training:
                script = "res://tools/backend/career/check_career.gd"
            elif disturbed:
                script = "res://tools/backend/service/check_link.gd"
            elif load:
                script = "res://tools/backend/service/check_load.gd"
            else:
                script = "res://tools/backend/service/check_hosted.gd"
            flags = ("--hosted", "--sports") if training else ()
            if full:
                flags = ("--full", "--soak") if soak else ("--full",)
            monitor = asyncio.create_task(rss(server.pid)) if load else None
            client = await asyncio.create_subprocess_exec(
                os.getenv("GODOT", "godot"), "--headless", "--path", BACKEND.parent, "--script",
                script, "--", endpoint, cert, *flags)
            try:
                if backlog:
                    await seed_backlog(env)
                status = await asyncio.wait_for(client.wait(), 2300 if soak else 300 if full else 335 if training else 125)
                if load:
                    metrics = probe(port, "/diagnostics")
                    print("Server metrics:", json.dumps(metrics, sort_keys=True))
                if status:
                    raise RuntimeError(f"Hosted Godot checks failed (exit {status})")
                if load:
                    if env.get("TRACEN_EXPECT_POOL") and not metrics:
                        raise RuntimeError("Missing loopback diagnostics")
                    leaks = ("active", "inFlight", "waiting", "timeouts", "live", "liveStreams", "replayStreams",
                             "loginInFlight", "oldestCheckpointMs",
                             "uncertainCommits", "cleanupFailures", "leaseReleaseFailures", "skippedRollbacks",
                             "pruneFailures", "expireFailures")
                    if metrics and any(metrics.get(key, 0) for key in leaks):
                        raise RuntimeError("Pool, stream or transaction cleanup failed after load")
                    if backlog:
                        for key in ("prune", "expire"):
                            if metrics[key + "Full"] != 10 or metrics[key + "Rows"] != 5003:
                                raise RuntimeError("Incomplete cleanup: " + key)
                        print("Cleared both backlogs over multiple rounds, 10 full batches per table.")
                if drop_reply and not dropped:
                    raise RuntimeError("Missing lost-response check")
            finally:
                if monitor:
                    monitor.cancel()
                    await asyncio.gather(monitor, return_exceptions=True)
                if client.returncode is None:
                    client.terminate()
                    await client.wait()
    finally:
        if server.returncode is None:
            server.terminate()
            await asyncio.wait_for(server.wait(), 32)
        if logs is not None:
            await logs


if __name__ == "__main__":
    modes = {"--training", "--load", "--link", "--full", "--soak", "--backlog"}
    if len(sys.argv) > 2 or set(sys.argv[1:]) - modes:
        sys.exit("Choose one of --training, --load, --link, --full, --soak or --backlog")
    instrument = bool({"--load", "--full", "--soak", "--backlog"} & set(sys.argv))
    with cluster(instrument=instrument) as (settings, folder):
        try:
            asyncio.run(serve(settings, folder))
        except Exception:
            # A display failure must still check persisted intervals before the cluster disappears.
            if instrument:
                try:
                    report(settings, folder)
                except (OSError, RuntimeError, subprocess.SubprocessError, ValueError) as error:
                    print("Additional database check failed:", error, file=sys.stderr)
            raise
        else:
            if instrument:
                report(settings, folder)
