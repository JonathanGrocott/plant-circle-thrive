# Plant Circle Admin

Internal Next.js admin for curated plant data workflows.

## Features

- Trigger Shopify inference import
- Trigger CSV import
- Browse catalog plants
- Edit plant care envelopes and review status
- Inspect review queue and version history

## Setup

```bash
pnpm install
NEXT_PUBLIC_API_BASE_URL=http://localhost:8080 pnpm --filter @plantcircle/admin dev
```

For production build:

```bash
NEXT_PUBLIC_API_BASE_URL=https://api.your-domain.com pnpm --filter @plantcircle/admin build
pnpm --filter @plantcircle/admin start
```

## Validation

```bash
pnpm --filter @plantcircle/admin build
```
