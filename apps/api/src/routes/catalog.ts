import type { FastifyInstance } from "fastify";
import { prisma } from "../lib/prisma.js";

export async function catalogRoutes(app: FastifyInstance) {
  app.get("/v1/catalog/plants", async (request) => {
    const since = typeof request.query === "object" && request.query && "since" in request.query
      ? String((request.query as Record<string, string>).since)
      : undefined;

    const where = since
      ? { updatedAt: { gt: new Date(since) } }
      : {};

    const plants = await prisma.plantProfile.findMany({
      where,
      orderBy: { updatedAt: "asc" }
    });

    return {
      plants: plants.map((plant) => ({
        id: plant.id,
        name: plant.name,
        scientificName: plant.scientificName,
        shortDescription: plant.shortDescription,
        lightEnvelope: {
          minLux: plant.minLux,
          maxLux: plant.maxLux,
          preferredDirections: plant.preferredDirections,
          tolerancePercent: plant.tolerancePercent
        },
        preferredLightCategories: inferPreferredLightCategories(
          plant.minLux,
          plant.maxLux,
          plant.tolerancePercent
        ),
        isBeginnerFriendly: plant.isBeginnerFriendly,
        isPetSafe: plant.isPetSafe,
        productId: plant.productId,
        productPath: plant.productPath,
        productImageURL: plant.productImageUrl,
        careProfile: plant.careProfile,
        source: plant.source,
        sourceMetadata: plant.sourceMetadata,
        confidenceScore: plant.confidenceScore
      })),
      cursor: plants.at(-1)?.updatedAt.toISOString() ?? null
    };
  });
}

function inferPreferredLightCategories(minLux: number, maxLux: number, tolerancePercent: number) {
  const lowerBound = minLux * (1 - tolerancePercent);
  const upperBound = maxLux * (1 + tolerancePercent);
  const categories: Array<"low" | "medium" | "directLight"> = [];

  if (lowerBound < 700) {
    categories.push("low");
  }
  if (upperBound >= 700 && lowerBound < 1800) {
    categories.push("medium");
  }
  if (upperBound >= 1800) {
    categories.push("directLight");
  }

  return categories.length ? categories : ["medium"];
}
