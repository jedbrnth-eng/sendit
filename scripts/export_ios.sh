#!/usr/bin/env bash
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

# Exports the iOS Xcode project (preset "iOS", project only, no signing) and optionally builds it.
#
#   scripts/export_ios.sh [out_dir]                  # Xcode project in out_dir (default export/ios)
#   scripts/export_ios.sh [out_dir] --sim            # + build SendIt.app for the iOS Simulator
#   IOS_TEAM_ID=ABCDE12345 scripts/export_ios.sh     # your Apple team (needed for a real iPhone / TestFlight)
#
# Godot refuses to export iOS without an App Store Team ID, but the repo must not carry anyone's
# team. So this script writes IOS_TEAM_ID (or the placeholder 0000000000, fine for the simulator
# and for unsigned builds) into export_presets.cfg for the export only and puts the file back after.
# Version numbers come from the VERSION file. Docs: docs/IOS.md.
set -euo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
OUT="${1:-export/ios}"
SIM="${2:-}"
TEAM="${IOS_TEAM_ID:-0000000000}"
VERSION="$(tr -d '[:space:]' < VERSION)"
MODE="${IOS_EXPORT_MODE:-debug}"   # debug | release

case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac
mkdir -p "$OUT"
[ -d export ] && touch export/.gdignore

cp export_presets.cfg export_presets.cfg.ios-bak
restore() { mv -f export_presets.cfg.ios-bak export_presets.cfg; }
trap restore EXIT
python3 - "$TEAM" "$VERSION" <<'EOF'
import re, sys
team, version = sys.argv[1], sys.argv[2]
p = "export_presets.cfg"
s = open(p).read()
head, sep, ios = s.partition('name="iOS"')
assert sep, "no iOS preset in export_presets.cfg"
ios = re.sub(r'application/app_store_team_id="[^"]*"', f'application/app_store_team_id="{team}"', ios, count=1)
ios = re.sub(r'application/short_version="[^"]*"', f'application/short_version="{version}"', ios, count=1)
ios = re.sub(r'application/version="[^"]*"', f'application/version="{version}"', ios, count=1)
open(p, "w").write(head + sep + ios)
EOF

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . "--export-$MODE" iOS "$OUT/SendIt.ipa"
restore
trap - EXIT
[ -d "$OUT/SendIt.xcodeproj" ] || { echo "export failed: no $OUT/SendIt.xcodeproj"; exit 1; }
echo "XCODE_PROJECT $OUT/SendIt.xcodeproj"

# Godot 4.7.2's official simulator library is x86_64 only (despite the folder name
# ios-arm64_x86_64-simulator), so the Simulator build is x86_64. The iOS 27 Simulator refuses
# x86_64 apps; see docs/IOS.md.
if [ "$SIM" = "--sim" ]; then
	CONF=Debug; [ "$MODE" = release ] && CONF=Release
	xcodebuild -project "$OUT/SendIt.xcodeproj" -scheme SendIt -configuration "$CONF" \
		-sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
		-derivedDataPath "$OUT/dd-sim" ARCHS=x86_64 EXCLUDED_ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
		CODE_SIGNING_ALLOWED=NO build > "$OUT/xcodebuild-sim.log" 2>&1 \
		|| { tail -40 "$OUT/xcodebuild-sim.log"; exit 1; }
	APP="$(find "$OUT/dd-sim/Build/Products" -maxdepth 2 -name 'SendIt.app' | head -1)"
	echo "SIM_APP $APP"
fi
