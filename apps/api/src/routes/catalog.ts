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
        isBeginnerFriendly: plant.isBeginnerFriendly,
        isPetSafe: plant.isPetSafe,
        productId: plant.productId,
        productPath: plant.productPath
      })),
      cursor: plants.at(-1)?.updatedAt.toISOString() ?? null
    };
  });
}
