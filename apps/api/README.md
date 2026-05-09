# Plant Circle API (BFF)

Fastify + Prisma API for:

- Catalog sync and delivery (`GET /v1/catalog/plants`)
- Staff report creation (`POST /v1/reports`)
- Product deeplink generation (`GET /v1/products/:id/deeplink`)
- Admin import, curation updates, review queue, and version history

## Setup

```bash
cp .env.example .env
pnpm install
pnpm --filter @plantcircle/api prisma:generate
pnpm --filter @plantcircle/api prisma:push
pnpm --filter @plantcircle/api seed:catalog
pnpm --filter @plantcircle/api dev
```

If `pnpm install` reports ignored build scripts, run:

```bash
pnpm --filter @plantcircle/api prisma:generate
```

before building or running tests.

## Scripts

- `pnpm --filter @plantcircle/api dev`
- `pnpm --filter @plantcircle/api build`
- `pnpm --filter @plantcircle/api test`
- `pnpm --filter @plantcircle/api sync:catalog`
- `pnpm --filter @plantcircle/api seed:catalog`

## Shopify Catalog Sync

Live catalog sync uses the Shopify Admin GraphQL API so products can include rich
care metadata from product metafields and Shopify metaobjects. Configure:

- `SHOPIFY_STORE_DOMAIN`
- `SHOPIFY_ADMIN_ACCESS_TOKEN`
- `SHOPIFY_API_VERSION`

The token needs `read_products` and `read_metaobjects`. The sync maps Shopify
sunlight metaobjects into lux envelopes, humidity/care-level metafields into
`careProfile`, and pet-safety characteristics into `isPetSafe`.

## Required Environment Variables

- `DATABASE_URL`
- `APP_BASE_URL`
- `PUBLIC_SHOP_URL`

## Optional Report Email

`POST /v1/reports` creates the report either way. To also email the report to the submitted customer email, configure Resend:

- `RESEND_API_KEY`
- `REPORT_FROM_EMAIL`
- `REPORT_FROM_NAME`
- `REPORT_REPLY_TO_EMAIL`

Defaults and examples are in `.env.example`.
