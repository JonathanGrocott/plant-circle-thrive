import cors from "@fastify/cors";
import Fastify from "fastify";
import cron from "node-cron";
import { env } from "./lib/env.js";
import { prisma } from "./lib/prisma.js";
import { adminRoutes } from "./routes/admin.js";
import { catalogRoutes } from "./routes/catalog.js";
import { productRoutes } from "./routes/products.js";
import { reportRoutes } from "./routes/reports.js";
import { fetchShopifyProducts, inferPlantProfileFromShopify } from "./services/shopify.js";

const app = Fastify({ logger: true });
await app.register(cors, { origin: true });

await app.register(catalogRoutes);
await app.register(reportRoutes);
await app.register(productRoutes);
await app.register(adminRoutes);

app.get("/health", async () => ({ ok: true }));

cron.schedule("0 * * * *", async () => {
  try {
    const products = await fetchShopifyProducts(80);
    for (const product of products) {
      const inferred = inferPlantProfileFromShopify(product);
      await prisma.plantProfile.upsert({
        where: { id: inferred.id },
        update: {
          name: inferred.name,
          scientificName: inferred.scientificName,
          shortDescription: inferred.shortDescription,
          minLux: inferred.lightEnvelope.minLux,
          maxLux: inferred.lightEnvelope.maxLux,
          preferredDirections: inferred.lightEnvelope.preferredDirections,
          tolerancePercent: inferred.lightEnvelope.tolerancePercent,
          isBeginnerFriendly: inferred.isBeginnerFriendly,
          isPetSafe: inferred.isPetSafe,
          productId: inferred.productId,
          productPath: inferred.productPath,
          source: inferred.source,
          reviewStatus: inferred.reviewStatus,
          confidenceScore: inferred.confidenceScore
        },
        create: {
          id: inferred.id,
          name: inferred.name,
          scientificName: inferred.scientificName,
          shortDescription: inferred.shortDescription,
          minLux: inferred.lightEnvelope.minLux,
          maxLux: inferred.lightEnvelope.maxLux,
          preferredDirections: inferred.lightEnvelope.preferredDirections,
          tolerancePercent: inferred.lightEnvelope.tolerancePercent,
          isBeginnerFriendly: inferred.isBeginnerFriendly,
          isPetSafe: inferred.isPetSafe,
          productId: inferred.productId,
          productPath: inferred.productPath,
          source: inferred.source,
          reviewStatus: inferred.reviewStatus,
          confidenceScore: inferred.confidenceScore
        }
      });
    }
    app.log.info({ imported: products.length }, "hourly catalog sync finished");
  } catch (error) {
    app.log.error({ error }, "hourly catalog sync failed");
  }
});

const closeSignals: NodeJS.Signals[] = ["SIGINT", "SIGTERM"];
for (const signal of closeSignals) {
  process.on(signal, async () => {
    await prisma.$disconnect();
    process.exit(0);
  });
}

await app.listen({ host: "0.0.0.0", port: env.PORT });
