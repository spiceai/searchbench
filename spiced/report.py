#!/usr/bin/env python3
"""Check completed driver outputs and report coverage. Never rewrite driver files."""
import gzip
import json
import re
import sys
from pathlib import Path
from statistics import geometric_mean, median

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root))
from lib.check_results import parse_log

published = root / "runs/hippo-20261105"
reference = published / "clickhouse-pr17"


def column(engine):
    path, = (engine / "results").glob("*.json")
    return json.loads(path.read_text())


def timestamp(value):
    # Keep nanoseconds. datetime.fromisoformat truncates them to microseconds.
    date, _, fraction = value.replace("T", " ").removesuffix("Z").partition(".")
    return date + "." + fraction.ljust(9, "0")


def comparable(i, rows, spice):
    if i < 33:
        value, = rows
        return int(value)
    if i < 68:
        groups = []
        for line in rows:
            if spice:
                obj = json.loads(line)
                count = obj.pop("cnt")
                keys = list(obj.values())
            else:
                *keys, count = line.split("\t")
            if 61 <= i <= 65:
                keys = [timestamp(keys[0])]
            groups.append((*keys, int(count)))
        return sorted(groups)
    if i < 76:
        return [timestamp(json.loads(line)["Timestamp"] if spice else line.split("\t")[0])
                for line in rows]
    return len(rows)


def oracle():
    log, = (published / "extra/clickhouse-1p7g/rounds/r1-ch17").glob("*.results.log.gz")
    with gzip.open(log, "rt") as stream:
        blocks = stream.read().split("===== Q")[1:]
    answers = {int(block.split(" ", 1)[0]): block.split("----- result -----\n", 1)[1]
            .strip("\n").splitlines() for block in blocks}
    return answers


def hippodrome_tags():
    # Upstream result columns differ in length. Align by the original query ID.
    completed = []
    for engine in ("clickhouse-pr17", "duckdb-parquet", "datadog-byoc", "opensearch"):
        data = column(published / engine)
        completed.append({
            tag["id"] for tag, row in zip(data["query_tags"], data["result"], strict=True)
            if row and all(t is not None and 0 < t < 60 for t in row)
        })
    common = set.intersection(*completed)
    tags = [tag for tag in column(reference)["query_tags"] if tag["id"] in common]
    if len(tags) != 57 or len(common) != 57:
        raise ValueError("Unexpected Hippodrome reference workload")
    return tags


def check(paths, *, local=False):
    tags = hippodrome_tags()
    ids = [int(tag["id"][1:]) for tag in tags]
    baseline = None
    errors = []
    values = {i: [] for i in ids}
    builds = set()
    rounds = set()
    for path in paths:
        data = json.loads(path.read_text())
        rounds.add(data["system"])
        builds.add((data["build"], data["version"], data["dataset"]))
        logs = parse_log(str(path.with_suffix(".results.log")))
        if data["query_tags"] != tags or len(data["result"]) != len(tags) or len(logs) != len(tags):
            raise ValueError(f"{path}: expected all 57 Hippodrome queries and log sections")
        full = data["dataset"] == "otel_logs_1b"
        if full and baseline is None:
            baseline = oracle()
        if (full or local) and (not data.get("load_time") or not data.get("data_size")):
            errors.append(f"{path}: incomplete load accounting")
        if full and not local:
            if len(data.get("cpu") or []) != len(tags):
                raise ValueError(f"{path}: incomplete CPU accounting")
            label = re.sub(r"[^A-Za-z0-9._-]", "_", data["build"])
            record = root / "spiced/results/load" / f"otel_logs_1b.{label}.json"
            if not record.exists():
                record = path.parent / "load" / record.name
            load = json.loads(record.read_text())
            if (load.get("engine_version") != data["version"]
                    or (load.get("load_cpu_containers") or 0) <= 0 or (load.get("load_cpu") or 0) <= 0
                    or any(load[k] != data[k] for k in ("dataset", "build", "load_time", "data_size"))):
                errors.append(f"{path}: missing engine CPU or mismatched load record")
        completed = 0
        # The driver numbers log sections sequentially. The reference uses the full
        # workload, so look up its rows by query ID and our CPU samples by position.
        for pos, (i, times, (count, rows)) in enumerate(zip(ids, data["result"], logs, strict=True)):
            if len(times) != 3 or any(t is None or not 0 < t < 60 for t in times):
                errors.append(f"{path}: Q{i:02} failed or capped {times}")
                continue
            if full and not local and (len(data["cpu"][pos] or []) != 3 or
                    any(t is None or t < 0 for t in data["cpu"][pos])):
                errors.append(f"{path}: Q{i:02} missing CPU")
            if count != str(len(rows)) or not rows:
                errors.append(f"{path}: Q{i:02} missing or inconsistent rows")
                continue
            if full and comparable(i, rows, True) != comparable(i, baseline[i], False):
                errors.append(f"{path}: Q{i:02} differs from the published reference")
                continue
            values[i].append((times[0], min(times[1:])))
            completed += 1
        print(f"{path}: {completed}/{len(tags)} completed, {sum(len(v) for v in data['result'])} timing slots")
    if len(builds) != 1:
        errors.append("Different builds or datasets")
    if errors:
        raise SystemExit("\n".join(errors))
    if full and not local:
        if len(paths) != 3 or len(rounds) != 3:
            raise ValueError("Supply three rounds with distinct --version labels")
        for index, name in enumerate(["cold", "hot"]):
            result = geometric_mean(median(t[index] for t in v) for v in values.values())
            print(f"{name} geomean over 57 queries: {1000 * result:.3f} ms")


if __name__ == "__main__":
    if not sys.argv[1:]:
        raise SystemExit("Usage: python3 report.py results/<round>.json ...")
    check([Path(arg).resolve() for arg in sys.argv[1:]])
