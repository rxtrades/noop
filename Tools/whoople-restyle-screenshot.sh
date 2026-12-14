#!/usr/bin/env bash
# Capture Whoople restyle simulator screenshots (DEBUG demo screens).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT="${1:-$ROOT/screenshots/restyle}"
mkdir -p "$OUT"

SCHEME="NOOPiOS"
PROJECT="Strand.xcodeproj"
DEST="platform=iOS Simulator,name=iPhone 16 Pro"
UDID=""

pick_sim() {
  if xcrun simctl list devices available | grep -q "iPhone 17 Pro"; then
    DEST="platform=iOS Simulator,name=iPhone 17 Pro"
  elif xcrun simctl list devices available | grep -q "iPhone 16 Pro"; then
    DEST="platform=iOS Simulator,name=iPhone 16 Pro"
  fi
  UDID="$(xcrun simctl list devices available | grep -E 'iPhone (16|17) Pro \(' | head -1 | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')"
}

pick_sim
echo "Using simulator: $DEST ($UDID)"

DERIVED="$ROOT/build/DerivedData-Restyle"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -destination "$DEST" \
  -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO build-for-testing \
  | xcbeautify || true

APP="$DERIVED/Build/Products/Debug-iphonesimulator/NOOPiOS.app"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist" 2>/dev/null || echo '')"
if [[ -z "$BUNDLE_ID" ]]; then
  echo "Could not read bundle id from $APP"
  exit 1
fi

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl install "$UDID" "$APP"

# Optional food demo photo (create tiny placeholder if missing)
DEMO_DIR="$HOME/Library/Developer/CoreSimulator/Devices/$UDID/data/Containers/Data/Application"
# meal.jpg is optional; FoodDemo seeds without photo

common_args=(
  "-WhoopleRestyleDemo" "YES"
  "-WhoopleFoodDemo" "YES"
  "--demo-seed"
)

shot() {
  local name="$1"
  local screen="$2"
  shift 2
  echo "Capturing $name ($screen)..."
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$BUNDLE_ID" \
    "${common_args[@]}" \
    "--demo-screen" "$screen" \
    "$@" \
    || true
  sleep 3
  xcrun simctl io "$UDID" screenshot "$OUT/${name}.png"
}

shot "01-home-light" "restyle-home"
shot "02-quick-add" "restyle-quickadd"
shot "03-food" "restyle-food"
shot "04-hydration" "restyle-hydration"
shot "05-move" "restyle-move"
shot "06-home-dusk" "restyle-home-dark"

echo "Screenshots in $OUT"