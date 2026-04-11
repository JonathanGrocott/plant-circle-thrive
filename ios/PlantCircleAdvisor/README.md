# PlantCircleAdvisor iOS Runbook

Native iOS app for indoor plant recommendations using AR scanning and sensor fusion.

## Tech Stack

- SwiftUI + Observation
- SwiftData
- ARKit + RealityKit (scene depth/mesh placement zones)
- CoreLocation heading for directional context

## Local Setup

```bash
cd ios/PlantCircleAdvisor
xcodegen generate
open PlantCircleAdvisor.xcodeproj
```

## Build Targets

- Simulator tests:

```bash
xcodebuild test -project PlantCircleAdvisor.xcodeproj -scheme PlantCircleAdvisor -destination 'platform=iOS Simulator,name=iPhone 17'
```

- Generic iOS device build (signing required):

```bash
xcodebuild build -project PlantCircleAdvisor.xcodeproj -scheme PlantCircleAdvisor -destination 'generic/platform=iOS'
```

## Running On A Physical iPhone

1. Plug in iPhone and unlock it.
2. Open `PlantCircleAdvisor.xcodeproj`.
3. Select the `PlantCircleAdvisor` target.
4. In `Signing & Capabilities`:
   - Team: your Apple Development team
   - Signing: `Automatically manage signing`
5. Set run destination to your iPhone and press Run.

## Troubleshooting

### "Cannot find 'PlantCircleTheme' / 'PlantCircleHeroCard' in scope"

Cause: Generated Xcode project is stale or theme file is missing from target membership.

Fix:

```bash
cd ios/PlantCircleAdvisor
xcodegen generate
```

Then in Xcode:

- `Product > Clean Build Folder`
- Ensure `App/PlantCircleTheme.swift` is present under target `PlantCircleAdvisor` in `Build Phases > Compile Sources`.

### "The developer disk image could not be mounted" / `kAMDMobileImageMounterDeviceLocked`

Cause: Device locked or trust/session issue.

Fix:

1. Unlock iPhone and keep it unlocked.
2. Tap `Trust This Computer` on device if prompted.
3. Reconnect cable and retry Run.
4. If needed: Xcode > Window > Devices and Simulators, re-pair device.

### Signing error: "requires a development team"

This repo is configured with automatic signing defaults in `project.yml`.

If you still see this in Xcode:

- Re-select Team in `Signing & Capabilities`
- Re-run `xcodegen generate`

### AR/RealityKit warnings in Simulator logs

Warnings like missing `engine:*` materials can appear in Simulator and are typically non-fatal. Use a physical device for real AR behavior validation.

## Manual QA Pass Before Shipping

- AR Advisor scan can collect samples and submit recommendations.
- Suggested Plants page shows ranked matches.
- Product deeplinks open Plant Circle storefront.
- Manual scan and plant-check flows still work.
- Staff report flow creates share link.
