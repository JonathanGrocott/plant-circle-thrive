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

## Live Shopify Catalog Sync

The app uses Plant Circle's public Shopify product JSON endpoints to enrich the local advisory catalog with real storefront links and live product imagery.

- Catalog list endpoint:
  - `https://plantcircle.com/products.json?limit=<N>&page=<P>`
- Per-product endpoint:
  - `https://plantcircle.com/products/<handle>.json`

### How The Sync Works

1. On launch, the app seeds a local offline catalog from [SeedCatalog.swift](/Users/jg/Documents/github/plant-circle-thrive/ios/PlantCircleAdvisor/Models/SeedCatalog.swift).
2. The startup task in [RootTabView.swift](/Users/jg/Documents/github/plant-circle-thrive/ios/PlantCircleAdvisor/App/RootTabView.swift) calls [ShopifyCatalogService.swift](/Users/jg/Documents/github/plant-circle-thrive/ios/PlantCircleAdvisor/Services/ShopifyCatalogService.swift).
3. The sync fetches multiple pages from Plant Circle's public Shopify catalog.
4. Curated seed plants are preserved as the high-confidence advisor set, but their live product handle, summary, and primary image are refreshed from Shopify.
5. Additional indoor plants are inferred from the broader Shopify catalog and added to the local cache.

### Filtering Rules

The broader sync is intentionally filtered so the advisor stays plant-focused:

- Included:
  - indoor plant products and common houseplant genera
- Excluded:
  - bundles and sets
  - pots, planters, accessories, watering cans
  - soil, bark, fibre, propagation media
  - outdoor and balcony plant listings
  - tubers and other clearly non-indoor catalog items

### Advisory Data Strategy

- Curated seeds:
  - keep manually defined `LightEnvelope` values for recommendation quality
- Inferred Shopify products:
  - derive approximate light ranges, beginner-friendliness, and pet-safety from product title/body/tag text
- All synced products:
  - store canonical product path and primary image URL for UI and deeplinks

### Fallback Behavior

- If Shopify is unreachable:
  - the app continues using the seeded offline catalog
- If a product image is missing or fails to load:
  - the UI shows a branded stock plant fallback with `No image available`
- If local data looks stale after schema changes:
  - delete the app from the device once and reinstall from Xcode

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
- Places tab ranks placement areas from the latest scan and can launch live placement for a selected plant.
- Product deeplinks open the live Plant Circle storefront product pages.
- Cart tab persists selected plants, updates quantities, and opens a Plant Circle cart URL when all items have variants.
- Recommendation cards load live Plant Circle product images when the storefront is reachable.
- `Check This Plant` from recommendations switches to the `Check` tab and preselects that plant.
- Plant Check shows a live product image when available and a fallback image state when not.
- Manual scan and plant-check flows still work.
- Staff report flow creates share link.
