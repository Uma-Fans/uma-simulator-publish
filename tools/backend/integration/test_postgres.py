"""Run the same Scala integration suite against a throwaway loopback PostgreSQL cluster."""

import os
import secrets
import shutil
import socket
import subprocess
import sys
import tempfile
from contextlib import contextmanager
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[3] / "backend"


@contextmanager
def cluster(*, instrument=False):
    with tempfile.TemporaryDirectory(prefix="tracen-pg-") as name:
        root = Path(name)
        data = root / "cluster"
        password = secrets.token_hex(32)
        secret = root / "secret"
        secret.write_text(password)
        secret.chmod(0o600)
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        subprocess.run(["initdb", "-D", data, "-U", "tracen_test", "--no-locale",
                        "-E", "UTF8", "-A", "scram-sha-256", "--pwfile", secret], check=True,
                       stdout=subprocess.DEVNULL)
        ctl = ["pg_ctl", "-w", "-D", str(data)]
        opts = f"-c unix_socket_directories='' -h 127.0.0.1 -p {port}"
        if instrument:
            opts += (" -c log_connections=on -c log_disconnections=on"
                     " -c shared_preload_libraries=pg_stat_statements")
            with (data / "postgresql.conf").open("a") as out:
                out.write("\nlog_line_prefix='%m [%p] '\n")
        subprocess.run([*ctl, "-l", root / "log", "-o", opts, "start"], check=True)
        try:
            env = dict(os.environ, TRACEN_TEST_PG_URL=f"jdbc:postgresql://127.0.0.1:{port}/postgres",
                       TRACEN_TEST_PG_PASSWORD=password)
            yield env, root
        finally:
            subprocess.run([*ctl, "-m", "fast", "stop"], check=True)


if __name__ == "__main__":
    with cluster() as (settings, _):
        test = sys.argv[1:] or ["test"]
        jar = settings.get("SBT_LAUNCH_JAR")
        sbt = ["java", "-Dsbt.supershell=false", "-jar", jar] if jar else [shutil.which("sbt") or "sbt", "-batch"]
        subprocess.run([*sbt, *test], cwd=BACKEND, env=settings, check=True)
