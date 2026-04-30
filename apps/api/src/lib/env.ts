import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { z } from "zod";

const emptyStringToUndefined = (value: unknown) => value === "" ? undefined : value;

loadLocalEnv();

const envSchema = z.object({
  PORT: z.coerce.number().default(8080),
  DATABASE_URL: z.string().min(1),
  APP_BASE_URL: z.string().url().default("http://localhost:8080"),
  PUBLIC_SHOP_URL: z.string().url().default("https://plantcircle.com"),
  SHOPIFY_STORE_DOMAIN: z.string().default("plantcircle.com"),
  SHOPIFY_ADMIN_ACCESS_TOKEN: z.string().optional(),
  SHOPIFY_API_VERSION: z.string().default("2025-10"),
  RESEND_API_KEY: z.preprocess(emptyStringToUndefined, z.string().optional()),
  REPORT_FROM_EMAIL: z.preprocess(emptyStringToUndefined, z.string().email().default("reports@plantcircle.com")),
  REPORT_FROM_NAME: z.preprocess(emptyStringToUndefined, z.string().default("Plant Circle")),
  REPORT_REPLY_TO_EMAIL: z.preprocess(emptyStringToUndefined, z.string().email().optional())
});

export const env = envSchema.parse(process.env);

function loadLocalEnv() {
  const currentFile = fileURLToPath(import.meta.url);
  const envPath = path.resolve(path.dirname(currentFile), "../../.env");
  if (!fs.existsSync(envPath)) {
    return;
  }

  const content = fs.readFileSync(envPath, "utf8");
  for (const line of content.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) {
      continue;
    }

    const separatorIndex = trimmed.indexOf("=");
    if (separatorIndex === -1) {
      continue;
    }

    const key = trimmed.slice(0, separatorIndex).trim();
    const rawValue = trimmed.slice(separatorIndex + 1).trim();
    if (!key || process.env[key] !== undefined) {
      continue;
    }

    process.env[key] = rawValue.replace(/^["']|["']$/g, "");
  }
}
