# Server

PostgreSQL functions and access rules for shared groups. The app works without a server; a group is only transferred after somebody invites others or switches on the backup.

| Path | Content |
|---|---|
| `migrations/` | The schema in use. All tables start with `sg_` |
| `tests/access_test.sql` | Attacks and rules, runs in a transaction that is rolled back |
| `tests/run_plain.sh` | The same checks against a plain PostgreSQL, without Docker |
| `legacy/` | Schema of older app versions, for reference only. Never apply it |
| `legacy/close_old_tables.sql` | The exception: locks the tables of the old app on a server that still has them. `open_old_tables.sql` is the way back |

## Principles

- No table can be read or written directly. The only exception is the change counter `sg_groups(id, seq)`, which members may read so that Realtime can tell them to fetch.
- Every function checks membership itself and answers unknown and foreign groups in the same way.
- Every change carries the version it is based on. The server never overwrites a newer version.
- Every change has an id and is applied once, however often it is sent.

## Test locally

```sh
npx supabase start
eval "$(npx supabase status -o env | grep -E '^(API_URL|ANON_KEY|DB_URL)=')"
psql "$DB_URL" -qAtX -f supabase/tests/access_test.sql
SG_TEST_URL="$API_URL" SG_TEST_KEY="$ANON_KEY" SG_TEST_REALTIME=1 flutter test test/server
npx supabase stop
```
