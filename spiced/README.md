# spiced

## Run locally with existing data

From a checkout next to `spiceai/`, run the following commands on macOS.
Use Python 3.10+ and a release build at `../spiceai/target/release/spiced`
relative to the repository root, or set `SPICED` to another executable.

```bash
brew install bash coreutils jq
./spiced/run-local
```

The default is one round on 10M rows. The script looks for a single
`/Volumes/*/searchbench/otel_logs_10m/part_000.parquet`. To select the
data directory explicitly or run more rounds, use for example

```bash
./spiced/run-local 100m --data-dir "/path/to/searchbench" --rounds 3
```

Supported scales are `100k`, `1m`, `10m`, `100m` and `1b`. The data directory
can also be set with `SEARCHBENCH_DATA_DIR`. The script skips downloads, creates
a fresh directory under `spiced-runs/` next to the dataset directories and
keeps a local index there. Later rounds in the same invocation reuse that
index. Each round restarts spiced before each query, runs three tries and
checks the 92 result sections. The run directory contains `r1.log`, raw
outputs in `spiced/results/` and engine logs and state in `spiced/.tmp/`.
Keep enough free space on the data volume for each index.

Local runs omit Linux CPU accounting and the public comparison summary.
macOS cannot drop the Linux page cache, so the first try may use cached data.

## Run the adapter directly

Run from this directory in a fresh checkout. Use Bash 5, GNU coreutils, Python 3.10+, curl, jq and a release build of spiced with native Cayenne full-text search and object-native state. The driver and its download helper are in [lib](../lib). The smoke download also needs PyArrow and requests.

```bash
export SPICED=/absolute/path/to/spiced
export SEARCHBENCH_DATASET=otel_logs_100k
export SEARCHBENCH_DATA_DIR=/absolute/path/to/searchbench
./benchmark.sh --index --version smoke
python3 report.py results/spiced_smoke_otel_logs_100k.json
```

For existing data set `SEARCHBENCH_SKIP_DOWNLOAD=yes`. Provide the parent of `otel_logs_100k/part_000.parquet` or the corresponding scale directory. The single-file adapter supports the smoke scales and 1B. The driver appends the dataset name. Use one checkout per build and unique HTTP and Flight ports for concurrent jobs (defaults 18090 and 15051, overridden by `SPICED_HTTP_PORT` and `SPICED_FLIGHT_PORT`).

## Reproduce the [public 1B workload](../runs/hippo-20261105)

Use a fresh Linux m8gd.4xlarge in us-east-1 with root access for cache drops, cgroup v2, a recent AWS CLI supporting conditional PutObject, and instance role access to a fresh same-region S3 prefix. Without `SPICED_STATE` the adapter uses local disk for development. Confirm the corpus SHA-256 is `7489ed3eb8b2a012ade92d11f7bd785f5cc322393c4e0414dce843fec9fa06fc`.

```bash
export SPICED=/absolute/path/to/spiced AWS_REGION=us-east-1
export SPICED_STATE=s3://your-bucket/state/unique-run/
export SEARCHBENCH_BUILD=$(sha256sum "$SPICED" | cut -d' ' -f1)
export SEARCHBENCH_DATA_DIR=/mnt/data SEARCHBENCH_DATASET=otel_logs_1b
export SEARCHBENCH_CPU=on SEARCHBENCH_CPU_SLICE=searchbench.slice
mkdir "/sys/fs/cgroup/$SEARCHBENCH_CPU_SLICE"
export SEARCHBENCH_RESTART=yes SEARCHBENCH_TRIES=3
export SEARCHBENCH_COLD_TIMEOUT=60 SEARCHBENCH_QUERY_TIMEOUT=60
./benchmark.sh --index --version r1
./benchmark.sh --version r2
./benchmark.sh --version r3
python3 report.py results/spiced_r?_otel_logs_1b.json
```

The first start uses an empty Spicepod. The timed load starts the real Spicepod, checks the row count and requires a native full-text plan. Subsequent starts reuse that index. Check `.tmp/spiced.log` for a single load and `.tmp/starts` for one restart per query. Reject any cache-drop warning. The upstream load record's `load_cpu_containers` is engine CPU from the dedicated cgroup. `load_cpu` also includes load client CPU. S3 object inventory excludes the prefix reservation. It does not measure GET requests.

## Query semantics and evidence

The upstream driver owns all timing, restarts, timeouts, logs and JSON. The query hook sends one SQL statement and reports curl's total request time. SQL and search result caches are disabled. The row identifier and body length are computed during ingestion.

- Q13 uses phrase slop. Q22–24, Q48–49 and Q59 use token regular expressions with insertions, deletions, substitutions and adjacent transpositions. Run `python3 fuzzy.py` to check the expansions. ASCII token boundaries and transposition semantics can differ between engines.
- Ranked queries use native text search where available. Q46–50 score each expanded token class as a single BM25 term in SQL. Q53 filters before limiting. Scores and tied hits are engine-specific.
- The report checks all 92 tags and result sections. For 1B it compares counts and groups against the published ClickHouse logs (Datadog for Q13), ordered timestamps for sorted fetches and cardinality for unordered fetches. It checks ranked result size and score order. These checks do not establish identical top hits or full document equality.
- The 57 common queries are derived from the four published columns. For three complete rounds, the report takes the median cold time and median of the two-try minima per query, then the geometric mean across those 57. Inspect the raw files alongside any comparison. Smoke runs do not produce a comparison.
