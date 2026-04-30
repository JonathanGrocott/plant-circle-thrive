# Plant Circle Demo Runbook

## Update the Plant Catalog Before a Phone Demo

For the live iPhone demo, use the app's built-in storefront refresh. You do not need the local API.

### Recommended Phone Demo Path

1. Confirm the iPhone has internet access.
2. Confirm the latest app build is installed on the iPhone.
3. Force quit Plant Circle Advisor on the iPhone.
4. Reopen Plant Circle Advisor.
5. Wait 5-10 seconds on the first screen after launch.
6. Go to Suggested Plants or Check and confirm the plant list looks current.
7. Keep the app installed and do not delete it before the demo.

On launch, the app loads its local seed catalog first, then refreshes from:

```text
https://plantcircle.com/products.json
```

The refreshed products are saved into the app's local SwiftData cache, so the demo can continue using that cached catalog.

### If the Plant List Does Not Look Updated

1. Make sure the phone is online.
2. Force quit and reopen the app again.
3. Wait 10 seconds before scanning or opening Suggested Plants.
4. If the catalog still looks stale, delete the app from the iPhone, reinstall the latest build, and open it once while online.

Deleting and reinstalling clears the local catalog cache and forces the app to rebuild it from seed data plus the storefront refresh.

## Staff Catalog Refresh

Staff mode has a manual catalog refresh button in Settings:

1. Open Settings.
2. Switch User Mode to Staff.
3. Tap Refresh Storefront Catalog.
4. Wait for the status message showing how many plants were refreshed.

This uses the same public storefront feed as the launch refresh. It does not use localhost or the local API.

## Demo Day Checklist

1. Open the app once on the iPhone while online.
2. Wait 5-10 seconds for the storefront catalog refresh.
3. Run one scan.
4. Confirm Suggested Plants has current products.
5. Confirm Check can evaluate a selected plant.
6. Confirm Report opens the native Mail composer.

The catalog refresh and report email flows do not use the API. Report email uses the iPhone's configured Apple Mail account.
