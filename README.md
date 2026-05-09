# Plant Circle Thrive

Monorepo for the Plant Circle Indoor Advisor platform.

## Workspace Layout

- `ios/PlantCircleAdvisor`: Native iOS 17+ app (SwiftUI, SwiftData, ARKit/RealityKit)
- `apps/api`: Fastify + Prisma BFF for catalog sync, deeplinks, reports, and admin endpoints
- `apps/admin`: Next.js internal admin for curation and review workflow

## Product Scope (Current)

- AR-first iOS advisor flow:
  - Scan a location in AR using scene depth/mesh + sensor fusion
  - Submit scan and get ranked plant recommendations
  - Review ideal placement areas and live surface guidance for a selected plant
  - Add recommended plants to an in-app cart and open Plant Circle storefront/cart deeplinks
- Manual scan and plant-check fallback flows
- Staff report generation flow
- Plant Circle brand-themed UI system across iOS screens
- Live Shopify catalog enrichment with product images, variants, care metadata, and light categories
- Products API: `https://plantcircle.com/products.json?limit=5&page=1`

## Prerequisites

- Node.js 20+
- pnpm 10+
- Xcode 26+
- xcodegen (`brew install xcodegen`)

## Initial Setup

```bash
pnpm install
```

## API Setup

```bash
cd apps/api
cp .env.example .env
pnpm --filter @plantcircle/api prisma:generate
pnpm --filter @plantcircle/api prisma:push
pnpm --filter @plantcircle/api seed:catalog
pnpm --filter @plantcircle/api dev
```

## Demo Prep

For the current iPhone demo flow, the app refreshes the plant catalog directly from the public Plant Circle storefront feed on launch. The iOS app does not need a local API endpoint for catalog refresh or report email.

See [Demo Runbook](/Users/jg/Documents/github/plant-circle-thrive/DEMO_RUNBOOK.md) for the step-by-step pre-demo catalog checklist.

## Admin Setup

```bash
NEXT_PUBLIC_API_BASE_URL=http://localhost:8080 pnpm --filter @plantcircle/admin dev
```

## iOS Setup

```bash
cd ios/PlantCircleAdvisor
xcodegen generate
open PlantCircleAdvisor.xcodeproj
```

For full iOS build, device signing, and troubleshooting, see:
- [iOS Runbook](/Users/jg/Documents/github/plant-circle-thrive/ios/PlantCircleAdvisor/README.md)

## Validation Commands

Run these before merging to `main`:

```bash
pnpm --filter @plantcircle/api test
pnpm --filter @plantcircle/api build
pnpm --filter @plantcircle/admin build
cd ios/PlantCircleAdvisor && xcodegen generate
xcodebuild test -project PlantCircleAdvisor.xcodeproj -scheme PlantCircleAdvisor -destination 'platform=iOS Simulator,name=iPhone 17'
xcodebuild build -project PlantCircleAdvisor.xcodeproj -scheme PlantCircleAdvisor -destination 'generic/platform=iOS'
```

## Release Readiness Checklist

- [ ] API tests and build pass
- [ ] Admin production build passes
- [ ] iOS simulator tests pass
- [ ] iOS generic device build passes
- [ ] AR advisor flow manually verified on a physical iPhone
- [ ] Placement guidance and cart flows are manually verified on a physical iPhone
- [ ] Deep links open correct Plant Circle product pages and cart URLs
- [ ] Any new env vars documented in `apps/api/.env.example`
- [ ] `xcodegen generate` run after iOS source changes
