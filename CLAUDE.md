# CLAUDE.md

Guidance for working with this repository. The concept is in `docs/KONZEPT.md`, the architecture in `docs/ARCHITECTURE.md`. Read the latter before touching money, storage or sync.

## Commands

| Task | Command |
|---|---|
| Dependencies | `flutter pub get` |
| Format | `dart format .` |
| Lint | `flutter analyze` |
| Tests | `flutter test`, single file: `flutter test test/app/flows_test.dart` |
| Pictures of all screens | `flutter test --dart-define=PICTURES=<directory> test/app/screens_test.dart` |
| Access rules | `supabase/tests/run_plain.sh` (PostgreSQL via `PGHOST`, `PGPORT`, `PGUSER`) |
| Tests against a server | set `SG_TEST_URL` and `SG_TEST_KEY`, then `flutter test test/server` |
| Whole journeys on an emulator or simulator | start a server, then `SERVER_URL=... ANON_KEY=... tool/e2e/run.sh android` or `ios` |
| Texts | edit `lib/l10n/app_en.arb` and `app_de.arb`, then `flutter gen-l10n` |
| iOS simulator, Xcode 27 | `FLUTTER_XCODE_ARCHS=arm64 flutter build ios --simulator --debug` |

## Rules

- **Money is never a `double`.** Amounts are integers in the smallest unit of the currency, rates are exact decimals. Use `lib/core/money/`; do not calculate anywhere else.
- **The interface reads and writes only the local database**, through `Store`. It never waits for the network and never talks to the server itself, except on the screens for sharing.
- **An entry is written as a whole**, in one transaction with its operation in the outbox. Nothing is ever deleted locally or on the server, only marked.
- **Members are never removed**, only marked, so that old expenses stay correct.
- **Access is decided by the server**, in the functions of `supabase/migrations`. Tables are closed. Every new function needs an attack in `supabase/tests/access_test.sql`.
- **Never change a migration that is live.** Add a new one.
- **Every text exists in German and English.** No text in widgets, no currency symbol or number format by hand.
- **Colour never carries meaning alone.** There is always a word, a side or a sign.
- **Writing goes through `context.save`**, and a finished screen closes itself with `navigator.close(route)`. See "Screens" in the architecture.
- New screens go into `test/app/screens_test.dart`; it checks size of touch targets, labels, contrast and large text.
- No service that sees names or amounts besides our own server.
