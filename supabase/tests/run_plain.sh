#!/usr/bin/env bash
# Runs the server checks against a plain PostgreSQL (14 or newer), without
# Docker. Creates and drops the database sg_test.
# Usage: PGHOST=127.0.0.1 PGPORT=5432 PGUSER=postgres supabase/tests/run_plain.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export PGOPTIONS="--client-min-messages=notice"
psql -qX -d postgres -c 'drop database if exists sg_test' -c 'create database sg_test' 2>/dev/null
trap 'psql -qX -d postgres -c "drop database if exists sg_test"' EXIT
run() { psql -qX -v ON_ERROR_STOP=1 -d sg_test "$@"; }
run -f tests/shim.sql
for m in migrations/*.sql; do run -1 -f "$m"; done
run -At -f tests/access_test.sql 2>&1 | grep -E "ok  |ERROR|FAILED|PASSED|CONTEXT|LINE" | sed 's/^psql:[^ ]* NOTICE:  //'
