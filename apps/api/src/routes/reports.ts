import crypto from "node:crypto";
import type { FastifyInstance } from "fastify";
import { env } from "../lib/env.js";
import { prisma } from "../lib/prisma.js";
import { reportPayloadSchema } from "../lib/schemas.js";

export async function reportRoutes(app: FastifyInstance) {
  app.post("/v1/reports", async (request, reply) => {
    const parsed = reportPayloadSchema.safeParse(request.body);
    if (!parsed.success) {
      return reply.status(400).send({ error: parsed.error.flatten() });
    }

    const payload = parsed.data;
    const shareToken = crypto.randomBytes(8).toString("hex");

    const report = await prisma.staffReport.create({
      data: {
        customerName: payload.customerName,
        customerEmail: payload.customerEmail,
        staffName: payload.staffName,
        notes: payload.notes,
        snapshot: payload.snapshot,
        recommendationIds: payload.topRecommendations,
        shareToken
      }
    });

    return {
      reportId: report.id,
      shareUrl: `${env.PUBLIC_SHOP_URL}/pages/indoor-advisor-report?token=${report.shareToken}`
    };
  });
}
