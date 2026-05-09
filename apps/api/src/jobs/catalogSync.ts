import type { Prisma } from "@prisma/client";
import { prisma } from "../lib/prisma.js";
import { fetchShopifyProducts, inferPlantProfileFromShopify } from "../services/shopify.js";

function payloadFor(inferred: ReturnType<typeof inferPlantProfileFromShopify>) {
  return {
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
    productImageUrl: inferred.productImageURL ?? null,
    careProfile: inferred.careProfile as Prisma.InputJsonValue,
    sourceMetadata: inferred.sourceMetadata as Prisma.InputJsonValue,
    source: inferred.source,
    reviewStatus: inferred.reviewStatus,
    confidenceScore: inferred.confidenceScore
  };
}

async function run() {
  const products = await fetchShopifyProducts(200);
  let synced = 0;

  for (const product of products) {
    const inferred = inferPlantProfileFromShopify(product);
    const payload = payloadFor(inferred);

    await prisma.plantProfile.upsert({
      where: { id: inferred.id },
      update: payload,
      create: { id: inferred.id, ...payload }
    });
    synced += 1;
  }

  console.log(`Catalog sync complete. Records synced: ${synced}`);
  await prisma.$disconnect();
}

run().catch(async (error) => {
  console.error(error);
  await prisma.$disconnect();
  process.exit(1);
});
