import { z } from "zod";

export const lightEnvelopeSchema = z.object({
  minLux: z.number().positive(),
  maxLux: z.number().positive(),
  preferredDirections: z.array(z.string()).min(1),
  tolerancePercent: z.number().min(0).max(1)
});

export const plantProfileSchema = z.object({
  id: z.string().min(1),
  name: z.string().min(1),
  scientificName: z.string().min(1),
  shortDescription: z.string().min(1),
  lightEnvelope: lightEnvelopeSchema,
  isBeginnerFriendly: z.boolean(),
  isPetSafe: z.boolean(),
  productId: z.string().min(1),
  productPath: z.string().startsWith("/")
});

export const reportPayloadSchema = z.object({
  customerName: z.string().min(1),
  customerEmail: z.string().email(),
  staffName: z.string().min(1),
  notes: z.string().default(""),
  snapshot: z.record(z.any()),
  topRecommendations: z.array(z.string())
});

export const adminPlantUpdateSchema = z.object({
  actor: z.string().default("admin"),
  changeSummary: z.string().default("Manual update"),
  profile: plantProfileSchema.extend({
    source: z.string().default("curated"),
    reviewStatus: z.enum(["pending", "approved", "rejected"]).default("approved"),
    confidenceScore: z.number().min(0).max(1).default(1)
  })
});

export type ReportPayload = z.infer<typeof reportPayloadSchema>;
export type PlantProfileInput = z.infer<typeof plantProfileSchema>;
