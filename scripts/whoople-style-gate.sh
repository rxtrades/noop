#!/usr/bin/env bash
# Whoople iOS restyle hygiene (Phase 4). Fails on legacy chrome leaks in Whoop surfaces.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

WHOOP_IOS='Strand/WhoopIOS'
P4_GLOB='WhoopSleepPlannerView|WhoopStressMonitorView|WhoopWeeklyTrendsView|WhoopTrendView|WhoopDashboardView|WhoopJournalView|WhoopJournalCustomizeView|WhoopCoachSheet|WhoopActivityFlow|WhoopLiveActivityView|WhoopActivityDetailView|WhoopBreathworkView|MealDetailView|FoodAdjustView|FoodSettingsView|WhoopleHealthMetricsView|WhoopleRestyle'

RESTYLE_FILES=(
  Strand/WhoopIOS/WhoopleRestyleChrome.swift
  Strand/WhoopIOS/WhoopleDetailScaffold.swift
  Strand/WhoopIOS/WhoopleRestyleHomeView.swift
)

fail=0

echo "== Whoople style gate (P4 surfaces) =="

# Em dash in string literals (non-comment lines) under P4-touched WhoopIOS files.
while IFS= read -r f; do
  if rg -n $'[\xE2\x80\x94]' "$f" | rg -v '^\s*//' | rg '"[^"]*[\xE2\x80\x94]' >/dev/null 2>&1; then
    echo "FAIL em dash in string literal: $f"
    rg -n $'[\xE2\x80\x94]' "$f" | rg -v '^\s*//' | rg '"[^"]*[\xE2\x80\x94]' || true
    fail=1
  fi
done < <(find "$WHOOP_IOS" -name '*.swift' | rg "$P4_GLOB" || true)

echo "-- whoopPageBackground in P4 files (legacy path should branch on whoopleRestyleActive) --"
rg -n '\.whoopPageBackground\(\)' "$WHOOP_IOS" --glob '*.swift' | rg "$P4_GLOB" || true

# recoveryGreen without an adjacent restyle branch (legacy fallbacks on the same line are OK).
while IFS= read -r line; do
  if [[ "$line" == *"lineColor: WhoopIOSDesign.recoveryGreen"* ]]; then
    continue
  fi
  if [[ "$line" != *"whoopleRestyleActive"* && "$line" != *"whoople ?"* ]]; then
    echo "FAIL bare WhoopIOSDesign.recoveryGreen: $line"
    fail=1
  fi
done < <(rg -n 'WhoopIOSDesign\.recoveryGreen' "$WHOOP_IOS" --glob '*.swift' | rg "$P4_GLOB" || true)

for pat in 'Color\.green' '\.purple'; do
  for f in "${RESTYLE_FILES[@]}"; do
    if [[ -f "$f" ]] && rg -n "$pat" "$f" >/dev/null 2>&1; then
      echo "FAIL $pat in $f"
      rg -n "$pat" "$f" || true
      fail=1
    fi
  done
done

echo "-- ultraThinMaterial in Whoople restyle files (informational) --"
for f in "${RESTYLE_FILES[@]}"; do
  rg -n 'ultraThinMaterial' "$f" 2>/dev/null || true
done

if [[ "$fail" -ne 0 ]]; then
  echo "Whoople style gate: FAILED"
  exit 1
fi

echo "Whoople style gate: OK"
exit 0