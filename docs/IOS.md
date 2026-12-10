# SendIt on iPhone and iPad

SendIt builds for iOS from the same project as the desktop game. The phone build uses Godot's
Mobile renderer, starts on the LOW graphics preset, shows on-screen touch controls and runs in
landscape only. Desktop behaviour is unchanged.

## What's different on a phone

- **Touch controls** (`scripts/mobile/`): STEER LEFT / STEER RIGHT under the left thumb, BRAKE
  and GAS under the right thumb (hold them; two fingers at once work, and you can roll your
  thumb from one steering pad to the other), and a PAUSE button under the clock. They press the
  same input actions as the keyboard. The title, garage, results and replay screens get a row of
  tap buttons; the pause and settings menus take taps directly.
- **Graphics**: Mobile renderer, 3D drawn at 75% resolution and scaled up, no MSAA (FXAA stays),
  smaller shadow maps, and a fresh install starts on LOW (no shadows, glow, light cones or
  mirrors). Any of it can be raised in Settings. AUTO quality is still on.
- **Menus**: no QUIT GAME (iOS apps are closed from the app switcher), no keyboard or fullscreen
  rows in Settings, and taller rows for fingers.
- **Steering** (Settings → TOUCH CONTROLS → STEERING):
  - **PADS**: the STEER LEFT / RIGHT pads above.
  - **TILT**: turn the phone like a wheel. It calibrates to however you hold the phone when the run
    starts (and again at GO), so you can hold it at any angle. TILT SENSITIVITY (50-200%: full lock
    at 26° at 100%), TILT DEADZONE (0-8°) and TILT DIRECTION (normal / inverted).
  - **WHEEL**: put a thumb anywhere on the left side and drag left/right; 170 px of drag is full
    lock, lifting centres the wheel.
  - **AUTO-THROTTLE**: the car is always on the gas and the GAS pad goes away; hold BRAKE to slow.
    TILT + AUTO-THROTTLE is one-thumb play (only BRAKE on screen).
- **Haptics** (Settings → TOUCH CONTROLS → HAPTICS, on by default): a light tick on every scored
  gap, a double tap when a combo banks, a long thud on a crash, three heavy beats on BUSTED, a snap
  and boom when a crate bursts open (`scripts/mobile/haptics.gd`, `Input.vibrate_handheld`).
- **Safe area**: the touch pads, buttons and the HUD (score, clock, speedo, pursuit panel) stay
  inside the notch, Dynamic Island and home bar insets (`DisplayServer.get_display_safe_area()`).
  The 3D view and every full-screen effect (police strobe, wreck flash, top shade) still go edge to
  edge: those effects are children of the HUD layer, never of the inset HUD root.
- **Background**: when the app goes to the background (home swipe, call, lock) the settings and
  profile are saved and a live run opens the pause menu.
- **Debug** (Settings → DEBUG): PERF OVERLAY (FPS, frame ms, p99, draw calls, triangles, 3D scale,
  preset) and PERF LOG FILE (one CSV row per second to `user://perf_log.csv`, see Performance).

Try the touch layer on a desktop with `godot --path . -- --touch` (the mouse acts as one finger;
`--no-touch` hides it on a touchscreen laptop). Proof args: `--steer=pads|tilt|wheel`,
`--auto-throttle`, `--fake-tilt=<deg>`, `--safe-inset=l,t,r,b` (fake phone insets in viewport px,
e.g. `145,0,145,26` for an iPhone 17 Pro Max), `--perf-overlay`, `--perf-log`.
`tools/probe_touch.gd` and `tools/probe_mobile.gd` check it end to end.

## 1. Export the Xcode project

You need Godot 4.7.2 with its export templates (they include `ios.zip`) and Xcode.

```bash
scripts/export_ios.sh export/ios            # writes export/ios/SendIt.xcodeproj + SendIt.pck
```

Godot refuses to export iOS without an Apple team ID, and the repo does not store anyone's.
The script writes `IOS_TEAM_ID` (or the placeholder `0000000000`, which is fine for the
Simulator) into `export_presets.cfg` for the export only, sets the version from `VERSION`, and
puts the file back afterwards. Bundle ID: `com.jedbrown.sendit`.

## 2. The iOS Simulator: blocked with the official Godot 4.7.2 templates

`scripts/export_ios.sh export/ios --sim` builds a Simulator app, but it cannot run on the
current Simulator. Godot 4.7.2's `ios.zip` ships its Simulator engine library
(`libgodot.ios.*.xcframework/ios-arm64_x86_64-simulator/libgodot.a`) for **x86_64 only**
(`lipo -info` says so), and the iOS 27 Simulator on Apple silicon refuses x86_64 apps
("does not contain code for any platform and CPU architecture combination that is runnable").
An arm64 Simulator build fails to link (`_main` undefined) because the arm64 slice is missing.

Ways forward, none done yet:
- Build Godot's iOS template from source with `scons platform=ios target=template_debug
  ios_simulator=yes arch=arm64` and point the preset's `custom_template/debug` at it.
- Use an older Simulator runtime that still runs Intel apps.
- Test on a real iPhone (section 3), which works.

If you do get a Simulator build running:
```bash
xcrun simctl boot "iPhone 17"
xcrun simctl install booted "$(find export/ios/dd-sim -name SendIt.app | head -1)"
xcrun simctl launch booted com.jedbrown.sendit
xcrun simctl io booted screenshot /tmp/sendit-sim.png
xcrun simctl shutdown booted
```
The Simulator's GPU is much slower than a phone's, so judge frame rate on a real device only.

## 3. Install on your own iPhone (free Apple ID is enough)

One-time setup on the Mac and phone:
1. Xcode → Settings → Accounts → **+** → sign in with your Apple ID. This creates a free
   "Personal Team".
2. Plug in the iPhone, tap **Trust** on the phone, and turn on Settings → Privacy & Security →
   **Developer Mode** (it appears after the first install attempt if it isn't there yet).

Build, install and launch (the team ID is the 10-character ID Xcode shows for your team):

```bash
IOS_TEAM_ID=<your team id> scripts/export_ios.sh export/ios
xcodebuild -project export/ios/SendIt.xcodeproj -scheme SendIt -configuration Debug \
  -destination 'id=<iPhone UDID>' -derivedDataPath export/ios/dd-dev \
  DEVELOPMENT_TEAM=<your team id> CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration build
xcrun devicectl device install app --device <iPhone UDID> \
  export/ios/dd-dev/Build/Products/Debug-iphoneos/SendIt.app
xcrun devicectl device process launch --device <iPhone UDID> com.jedbrown.sendit
```

`xcrun devicectl list devices` lists the UDID. Things you will see the first time:
- **"profile has not been explicitly trusted"** when it launches: on the phone open Settings →
  General → VPN & Device Management, tap your Apple ID under Developer App, then **Trust**.
  Launch again (or tap the icon).
- **"maximum number of installed apps using a free developer profile"**: a free team can have 3
  of its own apps on a phone at once. Delete one of the others first.
- A free-team install stops opening after **7 days**; build and install again to renew it.

## 4. TestFlight and the App Store (needs the paid program)

1. Join the **Apple Developer Program** (99 USD a year) with the same Apple ID.
2. In **App Store Connect** → Apps → **+** → New App: platform iOS, name, bundle ID
   `com.jedbrown.sendit` (register it under Certificates, Identifiers & Profiles first if it
   isn't offered), SKU of your choice.
3. Export a release build and archive it with your paid team:
   ```bash
   IOS_TEAM_ID=<team id> IOS_EXPORT_MODE=release scripts/export_ios.sh export/ios
   xcodebuild -project export/ios/SendIt.xcodeproj -scheme SendIt -configuration Release \
     -destination 'generic/platform=iOS' -archivePath export/ios/SendIt.xcarchive \
     DEVELOPMENT_TEAM=<team id> -allowProvisioningUpdates archive
   ```
   Then open the archive in Xcode (Window → Organizer) → **Distribute App** → App Store Connect
   → Upload. Raise `VERSION` (and so the build number) for every upload.
4. In App Store Connect → TestFlight, add yourself and other testers as **internal testers**.
   External testers need Apple's beta review first.

Already set in the project: export compliance (`ITSAppUsesNonExemptEncryption = false`, the
game makes no network requests), a privacy manifest from Godot (`PrivacyInfo.xcprivacy`; SendIt
collects no data), the 1024 px app icon, landscape only, full screen.

## Performance on a real iPhone

One command builds, installs, runs an autopilot drive with the perf log on, pulls the log back and
prints a summary (the team ID is read from a file and scrubbed from the output):

```bash
python3 scripts/mobile/device_run.py --udid <iPhone UDID> --team-file <file with your team id> \
  --release --seconds 80 --label mine          # add --no-build to rerun the installed build
python3 scripts/mobile/device_run.py --summarise export/ios/perf/mine_perf_log.csv
python3 scripts/mobile/device_shot.py --udid <UDID> --out export/ios/shots --at 8,12 -- --autodrive --pursuit=120
```

Game args reach the phone through `devicectl device process launch <bundle> -- -- <args>`.
Godot's `user://` on iOS is the app's `Documents` folder, so the log is
`Documents/perf_log.csv` in the app data container. `device_shot.py` takes real screen captures
(`devicectl device capture screenshot`), notch area included.

Measured on an iPhone 17 Pro Max (iOS 27), release build, LOW preset, 3D at 75%, autopilot on the
same seed, 60-80 s per run:

| Build | Mean fps | Worst 1 s | Seconds under 58 fps | p99 frame (median) | Frame pacing | Triangles |
|---|---|---|---|---|---|---|
| Before (120 Hz ProMotion, uncapped) | 91.5 | 50.2 | 6 of 60 | 19.5 ms | 120 fps for ~40 s, then 50-60 fps (phone heats) | 862k |
| Game-side 60 fps cap on the 120 Hz display link | 60.0 | 59.3 | 0 of 25 | 23.2 ms | 98% of frames off the 16.7 ms beat (8 / 25 ms judder) | 662k |
| **After: vsynced 60 Hz display link + LOD 4 px** | **59.9** | **57.2** | **2 of 64** | **18.0 ms** | **0.4% off-beat** | **667k** |

What changed:
- `scripts/export_ios.sh` turns off `CADisableMinimumFrameDurationOnPhone` (Godot's template turns
  it on), so iOS drives the game at an even 60 Hz. 120 Hz is not cheap on this game: it only
  holds for ~40 s before the phone throttles. `IOS_PROMOTION=1` keeps 120 Hz for experiments.
- `rendering/mesh_lod/lod_change/threshold_pixels.mobile=4.0`: the Meshy traffic switches to its
  lower LODs sooner (-23% triangles, no visible change at phone size).
- Draw calls stay ~1,750 per frame; the CPU side is not the limit (render CPU ~0.7 ms).

## Known gaps

- Tilt direction is unit-tested for both gravity sign conventions but not yet felt on a phone:
  if it steers the wrong way, Settings → TILT DIRECTION → INVERTED, and tell us.
- The HUD and menus are sized for a 1920×1080 canvas; on a phone they are readable but small.
