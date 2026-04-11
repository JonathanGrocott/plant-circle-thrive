import { z } from "zod";

const envSchema = z.object({
  PORT: z.coerce.number().default(8080),
  DATABASE_URL: z.string().min(1),
  APP_BASE_URL: z.string().url().default("http://localhost:8080"),
  PUBLIC_SHOP_URL: z.string().url().default("https://plantcircle.com"),
  SHOPIFY_STORE_DOMAIN: z.string().default("plantcircle.com"),
  SHOPIFY_ADMIN_ACCESS_TOKEN: z.string().optional(),
  SHOPIFY_API_VERSION: z.string().default("2025-10")
});

export const env = envSchema.parse(process.env);
