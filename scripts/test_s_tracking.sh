# Self-check for bin/s SQLite tracking. Run: bash scripts/test_s_tracking.sh
set -uo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/root/x" "$tmp/db"
cd "$tmp/root/x"
printf '#!/usr/bin/env bash\nexit 0\n' >ok
printf '#!/usr/bin/env bash\nexit 3\n' >fail
printf '#!/usr/bin/env bash\nexit 0\n' >quiet && touch quiet.notrack
printf 'exit 4\n' >src && touch src.inproc
chmod +x ok fail quiet src

export SCRIPTS_PATH="$tmp/root" SCRIPTS_LOCAL_DIR="$tmp/db"
unset S_INNER_CALL INHIBIT_S_INNER_CALL S_FORCE_INPROC
db="$tmp/db/s-scripts-meta.db"
s() { "$repo/bin/s" "$@"; }
q() { sqlite3 "$db" "$1"; }
failures=0
check() { [[ "$2" == "$3" ]] || { echo "FAIL $1: got '$2' want '$3'"; failures=1; }; }

s x ok "it's" two;  check "ok exit" $? 0
s x fail;           check "fail exit" $? 3
s x src;            check "inproc exit" $? 4
s x quiet;          check "notrack exit" $? 0
S_INNER_CALL=1 s x ok inner

check "rows" "$(q "select group_concat(substr(command, -4) || ':' || rc, ' ') from invocations order by rowid")" "x/ok:0 fail:3 /src:4"
check "args" "$(q "select args from invocations where command like '%/ok'")" "it's two"
check "ms set" "$(q 'select count(*) from invocations where ms is null')" 0
check "version" "$(q 'pragma user_version')" 1

# legacy DB: executions rows backfill rc=0, unmatched invocations stay NULL
rm "$db"
q "CREATE TABLE invocations (ID TEXT PRIMARY KEY, command TEXT NOT NULL, args TEXT NOT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
   CREATE TABLE executions (ID TEXT PRIMARY KEY, command TEXT NOT NULL, args TEXT NOT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
   INSERT INTO invocations (ID, command, args) VALUES ('a', 'old', ''), ('b', 'old', '');
   INSERT INTO executions (ID, command, args) VALUES ('a', 'old', '');"
s x ok
check "backfill" "$(q "select group_concat(ID || ':' || ifnull(rc, 'null'), ' ') from invocations where command = 'old'")" "a:0 b:null"
check "new row" "$(q "select rc from invocations where command like '%/ok'")" 0

[[ $failures -eq 0 ]] && echo "all tracking checks passed"
exit $failures
