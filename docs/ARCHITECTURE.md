# Architecture

Flutter app with a local SQLite database as its source of truth. Supabase (PostgreSQL, anonymous sign-in, Realtime) is only used for groups somebody shared.

```
screens ── Riverpod ── Store ── SQLite
                         │
                    SyncEngine ── SyncServer ── PostgreSQL functions
```

| Path | Content |
|---|---|
| `lib/core/money/` | Currencies, exact exchange rates, splitting, balances, payments, formatting, GiroCode. No Flutter, no storage |
| `lib/domain/` | The entries of a group and what follows from them |
| `lib/data/` | Local database, `Store`, import from older versions, exchange rates |
| `lib/sync/` | Merging, transfer, connection to the server |
| `lib/features/` | Screens, by topic |
| `lib/app/` | Start, theme, settings, providers |
| `supabase/` | Schema, access rules and their tests |

## Entries

A group consists of entries: the group itself, members, expenses, payments, recurring expenses. Each is one JSON document that is stored, versioned and transferred as a whole, so an expense can never arrive without its payers and shares.

Balances are not stored. They are calculated from the entries, and the same entries give the same result on every device.

## Money

- Amounts are integers in the smallest unit of the currency (EUR 2 decimals, JPY 0, KWD 3).
- When splitting, the remaining cents go to the largest remainders. Ties are broken by a hash of expense and person, so all devices agree and it is not always the same person.
- An expense in a foreign currency stores its rate, the source and the date of the rate. The total is converted first and then distributed. Without a rate the expense is shown but not counted.
- Suggested payments never change a balance. There are at most "number of people minus one".

## Local database

`split_genesis_2.db`. Every change writes the entry and an operation for the outbox in one transaction. The file of older versions, `split_genesis.db`, is read once on the first start and never changed. It stays as a backup.

## Sync

1. Send the operations from the outbox. Each has an id and names the version it is based on. The server applies an id once, however often it arrives.
2. If the server has a newer version, it rejects the operation. The app merges and sends again.
3. Fetch everything after the last known sequence number of the group.

| Two devices change the same entry | Result |
|---|---|
| different fields | both are kept |
| the same field, or both the amount or the split | the version transferred first stays, the other one is shown and can be applied with one tap |
| one deletes, one edits | deleted, the edit can be restored |

Amount, currency, rate, payers and split count as one field. A mix of two versions cannot occur.

`test/sync/sync_scenarios.dart` describes the eleven situations that must never lose data. They run against an in-memory server on every test run, and against real PostgreSQL in the CI.

## Access

There is no account. The first shared group or backup creates an anonymous user. All tables are closed, every access goes through a function that checks membership. Foreign and unknown groups get the same answer.

- **Invitations** are random codes of 12 characters. The server stores only a hash. They expire, have a limit of uses and can be revoked. The preview shows the name of the group and the number of people.
- **Removing access** takes effect at once and also ends the open invitations of that person.
- **Recovery code**: the replacement for an account when changing phones. Only a hash is stored.
- Attempts with codes are limited.
