import type { FastifyInstance } from "fastify";
import { env } from "../lib/env.js";
import { prisma } from "../lib/prisma.js";
import { buildProductDeeplink } from "../services/deeplink.js";

export async function productRoutes(app: FastifyInstance) {
  app.get("/v1/products/:id/deeplink", async (request, reply) => {
    const params = request.params as { id: string };

    const plant = await prisma.plantProfile.findFirst({
      where: {
        OR: [{ productId: params.id }, { id: params.id }]
      }
    });

    if (!plant) {
      return reply.status(404).send({ error: "Product not found" });
    }

    return {
      productId: plant.productId,
      url: buildProductDeeplink(env.PUBLIC_SHOP_URL, plant.productPath)
    };
  });
}
