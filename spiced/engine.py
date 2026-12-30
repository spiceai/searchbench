#!/usr/bin/env python3
"""SearchBench lifecycle hooks. The upstream driver owns the query loop."""
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import time
from urllib.request import urlopen
from urllib.parse import urlparse

work = Path(".tmp").resolve()
pid_file = work / "engine.pid"
identity = work / "build.json"
loaded = work / "loaded"
binary = shutil.which(os.environ.get("SPICED", "spiced"))
http = "127.0.0.1:" + os.environ.get("SPICED_HTTP_PORT", "18090")
state = os.environ.get("SPICED_STATE", (work / "state").as_uri() + "/")
pod = work / "logs.yaml"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def inventory(include_marker=False):
    if not state.startswith("s3://"):
        return [f.stat().st_size for f in (work / "state").rglob("*") if f.is_file()]
    url = urlparse(state)
    require(url.netloc and url.path.strip("/") and state.endswith("/"),
            "Set SPICED_STATE to s3://bucket/unique-prefix/")
    # AWS CLI paginates before applying the JSON query.
    output = subprocess.check_output([
        "aws", "s3api", "list-objects-v2", "--bucket", url.netloc,
        "--prefix", url.path[1:], "--output", "json", "--query", "Contents[].[Key,Size]",
    ])
    return [size for key, size in (json.loads(output) or [])
            if include_marker or key != url.path[1:] + ".searchbench"]


def install():
    require(not identity.exists(), "Use a fresh checkout for a new index build")
    require(not inventory(include_marker=True), "The state prefix must be empty before --index")
    if state.startswith("s3://"):
        url = urlparse(state)
        subprocess.run(["aws", "s3api", "put-object", "--bucket", url.netloc,
                        "--key", url.path[1:] + ".searchbench", "--if-none-match", "*"],
                       stdout=subprocess.DEVNULL, check=True)
    (work / "empty.yaml").write_text("version: v1\nkind: Spicepod\nname: empty\n")
    identity.write_text(json.dumps(build))
    (work / "initialized").write_text(os.environ["SPICED_SESSION"])


def running():
    if not pid_file.exists():
        return None
    pid = int(pid_file.read_text())
    require(pid > 1, "Invalid engine PID")
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return None
    ps = subprocess.run(["ps", "-ww", "-p", str(pid), "-o", "stat=,command="],
                        capture_output=True, text=True)
    if ps.returncode == 1 and not ps.stdout.strip():
        return None
    ps.check_returncode()
    cmd = ps.stdout.strip()
    if cmd.startswith("Z"):
        return None
    require(str(work) + "/" in cmd and f"--http {http} " in cmd,
            "PID belongs to a different process")
    return pid


def stop():
    if pid := running():
        os.kill(pid, signal.SIGTERM)
        for _ in range(450):
            try:
                os.kill(pid, 0)
            except ProcessLookupError:
                break
            time.sleep(0.1)
        else:
            raise SystemExit("spiced failed to stop")
    pid_file.unlink(missing_ok=True)


def start(loading=False):
    require(json.loads(identity.read_text()) == build, "Index belongs to a different build")
    if not loading and not loaded.exists():
        marker = work / "initialized"
        require(marker.exists() and marker.read_text() == os.environ["SPICED_SESSION"],
                "No completed load. Use --index in a fresh checkout")
    require(not running(), "Old spiced process is still running")
    require(loading or loaded.exists() or not pod.exists(), "Incomplete load")
    config = pod if loading or loaded.exists() else work / "empty.yaml"
    cmd = [binary, "--http", http, "--flight", "127.0.0.1:" + os.environ["SPICED_FLIGHT_PORT"],
           str(config)]
    if os.getenv("SEARCHBENCH_CPU") == "on":
        group = Path("/sys/fs/cgroup") / os.getenv("SEARCHBENCH_CPU_SLICE", "searchbench.slice")
        require((group / "cpu.stat").is_file(), "Create the SearchBench cgroup before the run")
        cmd = ["sh", "-ec", 'echo $$ > "$0/cgroup.procs"; exec "$@"', str(group), *cmd]
    with (work / "spiced.log").open("ab") as log:
        proc = subprocess.Popen(cmd, cwd=work, stdin=subprocess.DEVNULL, stdout=log,
                                stderr=log, start_new_session=True)
    pid_file.write_text(str(proc.pid))
    with (work / "starts").open("a") as out:
        print(proc.pid, config.name, file=out)
    return proc


def sql(statement, timeout):
    with urlopen(f"http://{http}/v1/sql", statement.encode(), timeout=timeout) as response:
        return json.load(response)


def check():
    require(not (work / "failed").exists(), "A lifecycle operation failed")
    require(running(), "spiced is stopped")
    with urlopen(f"http://{http}/v1/ready", timeout=3) as response:
        require(response.status == 200, "spiced is not ready")
    require(sql("SELECT 1 AS ok", 3) == [{"ok": 1}], "SQL readiness check failed")


def load():
    (work / "initialized").unlink()
    stop()
    require(not loaded.exists(), "Cannot overwrite an existing build")
    scale = os.environ["SEARCHBENCH_DATASET"].removeprefix("otel_logs_")
    expected = int(scale[:-1]) * {"k": 1000, "m": 10**6, "b": 10**9}[scale[-1]]
    parts = sorted(Path(os.environ["SEARCHBENCH_DATA_DIR"]).resolve().glob("part_*.parquet"))
    require(len(parts) == 1, "This adapter requires one part_*.parquet file")
    template = Path("spicepod.yaml").read_text()
    pod.write_text(template.replace("STATE_URI", json.dumps(state))
                   .replace("SOURCE_URI", json.dumps("file:" + str(parts[0]))))
    proc = start(loading=True)
    try:
        deadline = time.monotonic() + 6 * 3600
        while True:
            require(running(), "spiced exited during load. See .tmp/spiced.log")
            try:
                check()
                break
            except OSError:
                require(time.monotonic() < deadline, "Load readiness timeout")
                time.sleep(1)
        count = sql("SELECT count(*) AS n FROM otel_logs", 600)
        require(count == [{"n": expected}], f"Expected {expected} rows, got {count}")
        plan = sql("""EXPLAIN SELECT count(*) FROM otel_logs WHERE text_match("Body", 'error')""", 600)
        require("NativeMatchExec" in str(plan), "Expected a native Cayenne full-text plan")
        loaded.touch()
    except BaseException:
        if proc.poll() is None:
            proc.terminate()
        proc.wait(timeout=45)
        pid_file.unlink(missing_ok=True)
        raise


def size():
    sizes = inventory()
    require(sum(sizes) > 0, "No persisted data found")
    if action == "data-size":
        print(sum(sizes))
    else:
        print(json.dumps({"unit": "objects" if state.startswith("s3://") else "files",
                          "count": len(sizes)}))


action = Path(sys.argv[0]).name
# The driver ignores the status of start and stop. Block readiness on failure.
if action in ("start", "stop"):
    if action == "start":
        require(not (work / "failed").exists(), "A lifecycle operation failed")
    (work / "failed").touch()
if action in ("start", "install", "load"):
    require(binary, "Set SPICED to the spiced executable")
    binary = str(Path(binary).resolve())
    require(state.startswith("s3://") or state == (work / "state").as_uri() + "/",
            "Omit SPICED_STATE for local storage or set an S3 prefix")
    build = [os.environ["SEARCHBENCH_DATASET"], os.environ["SEARCHBENCH_BUILD"], state,
             binary, os.stat(binary).st_mtime_ns]
{"start": start, "stop": stop, "install": install, "load": load, "check": check,
 "data-size": size, "storage-units": size}[action]()
if action in ("start", "stop"):
    (work / "failed").unlink()
