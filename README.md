# Split Genesis

Split shared costs with friends, on trips and at home. iOS and Android, in German and English.

- **The numbers add up.** Amounts are whole cents, all balances of a group sum to zero, and every balance can be opened down to the single expenses behind it.
- **Nothing gets lost.** The app works without a network. It shows what has not been transferred yet, and deleted or overwritten entries can be brought back.
- **No hurdles.** No account, no daily limit. Others join with a link, a QR code or a 12-character code.

What the app is meant to be and why: [`docs/KONZEPT.md`](docs/KONZEPT.md) (German). How it is built: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Features

- Split equally, by amount, by percentage or by shares, with one or several payers
- 49 currencies, the rate of the day is stored with the expense and can be changed
- Recurring expenses, refunds and deposits
- As few payments as possible to settle up, with a GiroCode for euro transfers
- Search, history, statistics, export as CSV and PDF
- Shared groups with visible conflicts, a list of devices with access, and a recovery code for a new phone
- Light and dark, large text, labels for screen readers

## Status

Not in any store yet. Sharing needs a server, see below. Without one, everything except sharing and backup works.

## Build

Flutter 3.41.7 (the version the CI uses).

```sh
flutter pub get
flutter run
```

With a server for shared groups:

```sh
flutter run \
  --dart-define=SUPABASE_URL=https://example.org \
  --dart-define=SUPABASE_ANON_KEY=...
```

The server is a [Supabase](https://supabase.com) instance with the schema from [`supabase/migrations`](supabase/migrations) and anonymous sign-in switched on. Details and access rules: [`supabase/README.md`](supabase/README.md).

With Xcode 27, builds for the simulator need `FLUTTER_XCODE_ARCHS=arm64 flutter build ios --simulator`.

### Android release

Release builds are only signed if `android/key.properties` exists. The file is not part of the repository:

```properties
storeFile=/path/to/upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

## Test

```sh
flutter analyze
flutter test                      # everything that needs no server
supabase/tests/run_plain.sh       # access rules, against a plain PostgreSQL
```

The tests in `test/server` talk to a real server and are skipped unless `SG_TEST_URL` and `SG_TEST_KEY` are set. The CI starts one and runs them on every pull request.

On every pull request the real app is also operated on an Android emulator and an iOS simulator, see `tool/e2e/run.sh`. The pictures of every step are attached to the run.

## Privacy

No ads, no tracking, no analytics. A group stays on the device until somebody shares it. The long version: [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md).

Please report security problems privately through [GitHub security advisories](https://github.com/salahxiv/split-genesis/security/advisories), not as an issue.
