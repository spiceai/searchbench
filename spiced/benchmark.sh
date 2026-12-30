#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export ENGINE_NAME=spiced ENGINE_TAGS='["Rust","SQL","Cayenne","BM25"]'
export SEARCHBENCH_QUERIES="${SEARCHBENCH_QUERIES:-queries.sql}"
export SPICED="${SPICED:-spiced}"
export SPICED_HTTP_PORT="${SPICED_HTTP_PORT:-18090}"
export SPICED_FLIGHT_PORT="${SPICED_FLIGHT_PORT:-15051}"
export SEARCHBENCH_BUILD="${SEARCHBENCH_BUILD:-native}"

# One driver owns this checkout, including the upstream results directory.
SPICED_SESSION=$(python3 -c 'import secrets; print(secrets.token_hex(16))')
export SPICED_SESSION
mkdir -p .tmp
exec 9>.tmp/lock
python3 -c 'import fcntl; fcntl.flock(9, fcntl.LOCK_EX | fcntl.LOCK_NB)'
if [[ -f .tmp/engine.pid ]]; then
    ./stop
fi
trap './stop' EXIT
../lib/benchmark.sh "$@"
[[ ! -e .tmp/failed && ! -e .tmp/engine.pid ]]
