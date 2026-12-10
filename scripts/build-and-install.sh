#!/usr/bin/env bash
# Build the app for the simulator (Debug, compile check) and for the iPhone (Release),
# then install the Release build on the iPhone listed in scripts/device-id.local.
# Skips the phone step when that file is missing or the phone is not connected.
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root" || exit 1

project="Trans 🏳️‍⚧️ Keyboard.xcodeproj"
scheme="Trans 🏳️‍⚧️ Keyboard App"
derived="${TMPDIR:-/tmp}/trans-keyboard-derived"
app="$derived/Build/Products/Release-iphoneos/Trans 🏳️‍⚧️ Keyboard App.app"
device_file="$root/scripts/device-id.local"
stamp="$derived.stamp"

# Skip when no source changed since the last successful run (the Stop hook runs after every turn).
# Pass --force to build anyway.
source_hash="$(find "$root" -path "$root/.git" -prune -o \( -name '*.swift' -o -name '*.plist' -o -name '*.entitlements' -o -name '*.pbxproj' \) -type f -print0 | sort -z | xargs -0 cat | shasum | cut -d' ' -f1)"
if [ "${1:-}" != "--force" ] && [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$source_hash" ]; then
	echo "No code changes since last build; skipped (use --force to build)"
	exit 0
fi

echo "== Simulator build (Debug)"
if ! xcodebuild -project "$project" -scheme "$scheme" -configuration Debug \
	-sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build > "$derived.sim.log" 2>&1; then
	echo "Simulator build FAILED. See $derived.sim.log"
	grep -E "error:" "$derived.sim.log" | head -10
	exit 1
fi
echo "Simulator build OK"

echo "== Install on simulator (booted)"
sim_app="$(find "${TMPDIR:-/tmp}/trans-keyboard-derived/Build/Products/Debug-iphonesimulator" -maxdepth 1 -name '*.app' | head -1)"
if xcrun simctl install booted "$sim_app" 2>/dev/null; then
	xcrun simctl terminate booted com.testproject.UnwatchedUITests >/dev/null 2>&1
	xcrun simctl launch booted com.testproject.UnwatchedUITests >/dev/null 2>&1
	echo "Installed on simulator"
else
	echo "WARNING: simulator install skipped (no booted simulator)"
fi

if [ ! -f "$device_file" ]; then
	echo "No scripts/device-id.local; skipping iPhone install"
	echo "$source_hash" > "$stamp"
	exit 0
fi

echo "== iPhone build (Release)"
if ! xcodebuild -project "$project" -scheme "$scheme" -configuration Release \
	-sdk iphoneos -destination 'generic/platform=iOS' -allowProvisioningUpdates \
	-derivedDataPath "$derived" build > "$derived.device.log" 2>&1; then
	echo "WARNING: iPhone build FAILED. See $derived.device.log"
	grep -E "error:" "$derived.device.log" | head -10
	exit 1
fi
echo "iPhone build OK"

echo "== Install on iPhones"
failed=0
while read -r device; do
	[ -z "$device" ] && continue
	installed=0
	for attempt in 1 2 3; do
		if xcrun devicectl device install app --device "$device" "$app" > "$derived.install.$device.log" 2>&1; then
			installed=1
			break
		fi
		sleep 5
	done
	if [ "$installed" -eq 1 ]; then
		echo "Installed on $device"
	else
		echo "WARNING: install FAILED on $device. See $derived.install.$device.log"
		failed=1
	fi
done < <(tr -d '\r' < "$device_file" | grep -v '^[[:space:]]*$' | tr -d ' ')

if [ "$failed" -ne 0 ]; then
	echo "WARNING: one or more iPhone installs failed (phone off, locked, or not connected)"
	exit 1
fi
echo "$source_hash" > "$stamp"
exit 0
