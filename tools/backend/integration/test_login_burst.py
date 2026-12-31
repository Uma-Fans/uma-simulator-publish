"""Run live race checkpoints and career reads during registration bursts on disposable servers."""

import asyncio
import json
import secrets
from concurrent.futures import ThreadPoolExecutor

from test_hosted import probe, sql
from test_hosted_recovery import hosted
from test_postgres import cluster
from test_recovery import call
from test_stream import connect, start


def register(port, index):
    credentials = {"name": f"runner-{index}", "secret": secrets.token_hex(24), "register": True}
    try:
        reply = call(port, "signin", credentials)
        assert reply["token"]
        return True
    except RuntimeError as error:
        reply = error.args[0]
        if reply["code"] != "Busy" or not reply["message"].startswith("Sign-in busy"):
            raise
        return False


async def bursts(port):
    loop = asyncio.get_running_loop()
    accepted = 0
    # Keep the gameplay client independent of the registration workers.
    with ThreadPoolExecutor(max_workers=12) as workers:
        for wave in range(4):
            calls = [loop.run_in_executor(workers, register, port, wave * 12 + i) for i in range(12)]
            accepted += sum(await asyncio.gather(*calls))
            await asyncio.sleep(0.25)
    return accepted


async def check(env, size):
    async with hosted(env, pool_size=size) as port:
        token, career, race = start(port, "playing", secrets.token_hex(24))
        async with connect(port, token, career, race) as live:
            assert "tick" in await live.read()
            registrations = asyncio.create_task(bursts(port))
            reads = 0
            while not registrations.done() or reads < 8:
                reads += 1
                control = {"sequence": reads, "pace": 0.2, "steering": 0, "effort": 0.5}
                await live.send(json.dumps(control).encode())
                frame = await live.until("accepted", reads)
                view = await asyncio.to_thread(call, port, "listcareers", {}, token)
                assert [item["careerId"] for item in view["careers"]] == [career]
                await asyncio.sleep(0.09)
            accepted = await registrations
            metrics = probe(port, "/diagnostics")
            assert metrics["timeouts"] == metrics["loginInFlight"] == metrics["loginQuotaRefused"] == 0
            assert 0 < accepted < 48 and metrics["loginCapacityRefused"] == 48 - accepted
            checkpoint = int(sql(env, "SELECT tick FROM race_attempts"))
            assert checkpoint > 0

    # After disconnect and drain, the last input and every acknowledged step must be durable.
    tick = int(sql(env, f"""SELECT tick FROM race_attempts WHERE controller IS NULL AND held_until=0
        AND last_sequence={reads} AND tick=(SELECT max(until_tick) FROM race_input_chunks)"""))
    assert tick >= frame["tick"]
    print(f"Pool {size}: {accepted}/48 registered, {reads} reads and inputs, saved {checkpoint}, drained {tick}")


if __name__ == "__main__":
    for pool_size in (1, 2, 3, 8, 16):
        with cluster() as (settings, _):
            asyncio.run(check(settings, pool_size))
