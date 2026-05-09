import { z } from "zod";

export const lightCategorySchema = z.enum(["low", "medium", "directLight"]);

export const lightEnvelopeSchema = z.object({
  minLux: z.number().positive(),
  maxLux: z.number().positive(),
  preferredDirections: z.array(z.string()).min(1),
  tolerancePercent: z.number().min(0).max(1)
});

export const careProfileSchema = z.object({
  careLevel: z.enum(["easy", "moderate", "advanced"]),
  wateringIntervalDaysMin: z.number().positive().nullable().optional(),
  wateringIntervalDaysMax: z.number().positive().nullable().optional(),
  humidityPercentMin: z.number().min(0).max(100).nullable().optional(),
  humidityPercentMax: z.number().min(0).max(100).nullable().optional(),
  temperatureCelsiusMin: z.number().nullable().optional(),
  temperatureCelsiusMax: z.number().nullable().optional(),
  careNotes: z.array(z.string()).default([]),
  extractionConfidence: z.number().min(0).max(1)
});

export const plantProfileSchema = z.object({
  id: z.string().min(1),
  name: z.string().min(1),
  scientificName: z.string().min(1),
  shortDescription: z.string().min(1),
  lightEnvelope: lightEnvelopeSchema,
  preferredLightCategories: z.array(lightCategorySchema).min(1).optional(),
  isBeginnerFriendly: z.boolean(),
  isPetSafe: z.boolean(),
  productId: z.string().min(1),
  productPath: z.string().startsWith("/"),
  productImageURL: z.string().url().nullable().optional(),
  careProfile: careProfileSchema.nullable().optional()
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
