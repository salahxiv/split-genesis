#!/usr/bin/env bash
# The journeys and the invitation links with the real app on a running Android
# emulator or iOS simulator. Pictures and reports end up in build/e2e.
#
#   SERVER_URL=http://127.0.0.1:55321 ANON_KEY=... tool/e2e/run.sh android|ios
set -euo pipefail
cd "$(dirname "$0")/../.."
system=$1
out=build/e2e
mkdir -p "$out"
if [ "$system" = android ]; then
  device=$(adb devices | awk '$2 == "device" { print $1; exit }')
  app_url=${SERVER_URL/127.0.0.1/10.0.2.2} # the computer, seen from the emulator
  picture() { adb exec-out screencap -p > "$1"; }
  # On a slow computer the start screen of the emulator can hang. Its message
  # would cover the app.
  adb shell settings put global hide_error_dialogs 1
else
  device=$(xcrun simctl list devices booted -j | python3 -c \
    'import json, sys; print(next(d["udid"] for l in json.load(sys.stdin)["devices"].values() for d in l))')
  app_url=$SERVER_URL
  picture() { xcrun simctl io booted screenshot "$1" 2> /dev/null; }
  export FLUTTER_XCODE_ARCHS=arm64
fi
defines=(
  "--dart-define=SUPABASE_URL=$app_url"
  "--dart-define=SUPABASE_ANON_KEY=$ANON_KEY"
  "--dart-define=LIVE=${LIVE:-true}"
)

number=0
flutter test integration_test/app_test.dart -d "$device" -r expanded "${defines[@]}" 2>&1 |
  tee "$out/journeys.log" |
  while IFS= read -r line; do
    echo "$line"
    case $line in
      *"STEP "*) # Shows where the step before has ended.
        number=$((number + 1))
        step=${line##*STEP }
        picture "$out/journey-$(printf %02d $number)-before-${step%% *}.png" || true
        ;;
    esac
  done

if [ "$system" = android ]; then
  flutter build apk --debug "${defines[@]}"
  app=build/app/outputs/flutter-apk/app-debug.apk
else
  flutter build ios --simulator --debug "${defines[@]}"
  app=build/ios/iphonesimulator/Runner.app
fi
python3 tool/e2e/links.py "$system" "$app" "$out"
