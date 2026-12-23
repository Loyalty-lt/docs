#!/bin/bash
# Production database backup with a proven restore. Runs on the server (publish.sh sends it
# before every API deploy; it can also be run by hand):
#
#   bash db-backup.sh            # dump, restore into a throwaway PostgreSQL 16 container, compare, keep 7 days
#
# The dump is pg_dump's custom format in /root/db-backups/loyaltylt-<time>.dump. The restore check
# never touches the production server's databases: it starts a separate postgres:16-alpine
# container, restores the dump there, compares table and row counts with production, and removes
# the container. Exit code 0 only when the dump restored and the counts match.
set -euo pipefail

ENV_FILE=/var/www/vhosts/loyalty.lt/api.loyalty.lt/.env
DIR=/root/db-backups
KEEP_DAYS=7
IMAGE=postgres:16-alpine

value() { grep -E "^$1=" "$ENV_FILE" | tail -1 | cut -d= -f2- | sed -E 's/^"(.*)"$/\1/; s/\r$//'; }
export PGHOST PGPORT PGDATABASE PGUSER PGPASSWORD
PGHOST=$(value DB_HOST); PGPORT=$(value DB_PORT); PGDATABASE=$(value DB_DATABASE); PGUSER=$(value DB_USERNAME); PGPASSWORD=$(value DB_PASSWORD)
[ -z "$PGHOST" ] && PGHOST=127.0.0.1

mkdir -p "$DIR" && chmod 700 "$DIR"
stamp=$(date +%Y%m%d-%H%M%S)
dump="$DIR/loyaltylt-$stamp.dump"

start=$(date +%s)
pg_dump -Fc --no-owner --no-privileges -f "$dump"
chmod 600 "$dump"
echo "    dump: $dump ($(du -h "$dump" | cut -f1), $(( $(date +%s) - start ))s)"

# Row counts of every table, as "table count" lines, from whichever server psql is pointed at.
count_sql() {
  psql -Atc "select string_agg(format('select %L as t, count(*) as n from public.%I', tablename, tablename), ' union all ') from pg_tables where schemaname = 'public'"
}
live_counts=$(psql -At -F ' ' -c "$(count_sql)" | sort)

container="pgcheck-$stamp"
cleanup() { docker rm -f "$container" >/dev/null 2>&1 || true; }
trap cleanup EXIT
docker image inspect "$IMAGE" >/dev/null 2>&1 || docker pull -q "$IMAGE" >/dev/null
docker run -d --name "$container" --network none -e POSTGRES_PASSWORD=restorecheck -v "$DIR:/backups:ro" "$IMAGE" >/dev/null
# Over TCP: while initialising, the image runs a temporary server on the socket only, then restarts.
for _ in $(seq 1 60); do docker exec "$container" pg_isready -h 127.0.0.1 -U postgres -q && break; sleep 1; done
docker exec "$container" createdb -U postgres restore_check
start=$(date +%s)
if ! docker exec "$container" pg_restore -U postgres -d restore_check --no-owner --no-privileges --exit-on-error "/backups/$(basename "$dump")"; then
  echo "    RESTORE FAILED: the dump does not restore" >&2
  exit 1
fi
query=$(count_sql)
restored_counts=$(docker exec "$container" psql -U postgres -d restore_check -At -F ' ' -c "$query" | sort)
echo "    restored into a separate container in $(( $(date +%s) - start ))s"

tables_live=$(echo "$live_counts" | wc -l)
tables_restored=$(echo "$restored_counts" | wc -l)
# Rows written between the dump and the count are fine; a table that restored empty or short by
# more than 1 % (and 10 rows) is not.
short=$(join <(echo "$live_counts") <(echo "$restored_counts") | awk '{ live = $2; got = $3; if (got < live && live - got > 10 && (live - got) > live / 100) print $1 " live " live " restored " got }')
missing=$(comm -23 <(echo "$live_counts" | cut -d' ' -f1) <(echo "$restored_counts" | cut -d' ' -f1))
rows=$(echo "$restored_counts" | awk '{ s += $2 } END { print s }')

if [ "$tables_live" != "$tables_restored" ] || [ -n "$short" ] || [ -n "$missing" ]; then
  echo "    RESTORE CHECK FAILED: tables live $tables_live, restored $tables_restored" >&2
  [ -n "$missing" ] && echo "    missing: $missing" >&2
  [ -n "$short" ] && echo "    short: $short" >&2
  exit 1
fi
echo "    restore check ok: $tables_restored tables, $rows rows"

find "$DIR" -name 'loyaltylt-*.dump' -mtime +"$KEEP_DAYS" -delete
echo "    kept: $(ls "$DIR"/loyaltylt-*.dump | wc -l) dump(s), newest $dump"
