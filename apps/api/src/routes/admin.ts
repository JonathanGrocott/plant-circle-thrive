import type { FastifyInstance } from "fastify";
import type { Prisma } from "@prisma/client";
import { prisma } from "../lib/prisma.js";
import type { careProfileSchema } from "../lib/schemas.js";
import { adminPlantUpdateSchema } from "../lib/schemas.js";
import { parseCsvPlantImport } from "../services/importer.js";
import { fetchShopifyProducts, inferPlantProfileFromShopify } from "../services/shopify.js";

export async function adminRoutes(app: FastifyInstance) {
  app.post("/v1/admin/plants/import", async (request, reply) => {
    const body = request.body as { mode?: "shopify" | "csv"; csv?: string } | undefined;
    const mode = body?.mode ?? "shopify";

    let imported = 0;

    if (mode === "csv") {
      if (!body?.csv) {
        return reply.status(400).send({ error: "csv payload required for csv mode" });
      }

      const profiles = parseCsvPlantImport(body.csv);
      for (const profile of profiles) {
        await upsertProfile({ ...profile, source: "csv_import", reviewStatus: "pending", confidenceScore: 0.9 }, "CSV import");
        imported += 1;
      }
    } else {
      const products = await fetchShopifyProducts(120);
      for (const product of products) {
        const inferred = inferPlantProfileFromShopify(product);
        await upsertProfile(inferred, "Shopify inferred import");
        imported += 1;
      }
    }

    return { imported, mode };
  });

  app.patch("/v1/admin/plants/:id", async (request, reply) => {
    const params = request.params as { id: string };
    const parsed = adminPlantUpdateSchema.safeParse(request.body);

    if (!parsed.success) {
      return reply.status(400).send({ error: parsed.error.flatten() });
    }

    const { actor, changeSummary, profile } = parsed.data;
    if (params.id !== profile.id) {
      return reply.status(400).send({ error: "Path ID and profile.id must match" });
    }

    const updated = await upsertProfile(profile, changeSummary, actor);
    return { plant: updated };
  });

  app.get("/v1/admin/plants/review-queue", async () => {
    const queue = await prisma.plantProfile.findMany({
      where: { reviewStatus: "pending" },
      orderBy: [{ confidenceScore: "asc" }, { updatedAt: "desc" }],
      take: 100
    });

    return { items: queue };
  });

  app.get("/v1/admin/plants/:id/versions", async (request) => {
    const params = request.params as { id: string };
    const versions = await prisma.plantVersion.findMany({
      where: { plantProfileId: params.id },
      orderBy: { createdAt: "desc" },
      take: 50
    });

    return { versions };
  });
}

async function upsertProfile(
  profile: {
    id: string;
    name: string;
    scientificName: string;
    shortDescription: string;
    lightEnvelope: { minLux: number; maxLux: number; preferredDirections: string[]; tolerancePercent: number };
    isBeginnerFriendly: boolean;
    isPetSafe: boolean;
    productId: string;
    productPath: string;
    productImageURL?: string | null;
    careProfile?: typeof careProfileSchema._type | null;
    sourceMetadata?: Record<string, unknown>;
    source: string;
    reviewStatus: string;
    confidenceScore: number;
  },
  changeSummary: string,
  actor = "system"
) {
  const payload = {
    name: profile.name,
    scientificName: profile.scientificName,
    shortDescription: profile.shortDescription,
    minLux: profile.lightEnvelope.minLux,
    maxLux: profile.lightEnvelope.maxLux,
    preferredDirections: profile.lightEnvelope.preferredDirections,
    tolerancePercent: profile.lightEnvelope.tolerancePercent,
    isBeginnerFriendly: profile.isBeginnerFriendly,
    isPetSafe: profile.isPetSafe,
    productId: profile.productId,
    productPath: profile.productPath,
    productImageUrl: profile.productImageURL ?? null,
    careProfile: profile.careProfile === undefined ? undefined : profile.careProfile as Prisma.InputJsonValue,
    sourceMetadata: profile.sourceMetadata === undefined ? undefined : profile.sourceMetadata as Prisma.InputJsonValue,
    source: profile.source,
    reviewStatus: profile.reviewStatus,
    confidenceScore: profile.confidenceScore
  };

  const plant = await prisma.plantProfile.upsert({
    where: { id: profile.id },
    update: payload,
    create: { id: profile.id, ...payload }
  });

  await prisma.plantVersion.create({
    data: {
      plantProfileId: plant.id,
      actor,
      changeSummary,
      payload: payload as unknown as object
    }
  });

  return plant;
}
