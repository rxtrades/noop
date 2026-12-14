#!/usr/bin/env bash
# Capture Whoople restyle simulator screenshots (DEBUG demo screens).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT="${1:-$ROOT/screenshots/restyle}"
mkdir -p "$OUT"
MIN_WAIT_SEC="${WHOOPLE_RESTYLE_CAPTURE_WAIT:-15}"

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
echo "Minimum post-launch wait: ${MIN_WAIT_SEC}s (override with WHOOPLE_RESTYLE_CAPTURE_WAIT)"

if [[ ! -d "$PROJECT" ]]; then
  xcodegen generate
fi

DERIVED="$ROOT/build/DerivedData-Restyle"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -destination "$DEST" \
  -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO build \
  | xcbeautify

APP="$DERIVED/Build/Products/Debug-iphonesimulator/NOOP.app"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl uninstall "$UDID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$UDID" "$APP"

common_args=(
  "-WhoopleRestyleDemo" "YES"
  "-WhoopleFoodDemo" "YES"
  "--demo-seed"
)

wait_for_app() {
  local elapsed=0
  while (( elapsed < MIN_WAIT_SEC )); do
  sleep 1
  elapsed=$((elapsed + 1))
  done
}

shot() {
  local name="$1"
  local screen="$2"
  shift 2
  echo "Capturing $name ($screen)..."
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$BUNDLE_ID" \
    "${common_args[@]}" \
    "--demo-screen" "$screen" \
    "$@"
  wait_for_app
  xcrun simctl io "$UDID" screenshot "$OUT/${name}.png"
}

xcrun simctl ui "$UDID" appearance light

shot "01-home-light" "restyle-home" "-WhoopleRestyleAppearance" "light"
shot "02-quick-add" "restyle-quickadd" "-WhoopleRestyleAppearance" "light"
shot "03-food" "restyle-food" "-WhoopleRestyleAppearance" "light"
shot "04-hydration" "restyle-hydration" "-WhoopleRestyleAppearance" "light"
shot "05-move" "restyle-move" "-WhoopleRestyleAppearance" "light"

xcrun simctl ui "$UDID" appearance dark
shot "06-home-dusk" "restyle-home-dark" "-WhoopleRestyleAppearance" "dark"

xcrun simctl ui "$UDID" appearance light
shot "07-health" "restyle-health" "-WhoopleRestyleAppearance" "light"
shot "08-insights" "restyle-insights" "-WhoopleRestyleAppearance" "light"

echo "Screenshots in $OUT"