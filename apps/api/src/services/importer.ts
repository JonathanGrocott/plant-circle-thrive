import { parse } from "csv-parse/sync";
import { plantProfileSchema } from "../lib/schemas.js";

export function parseCsvPlantImport(csvContent: string) {
  const records = parse(csvContent, {
    columns: true,
    skip_empty_lines: true,
    trim: true
  }) as Array<Record<string, string>>;

  return records.map((record) =>
    plantProfileSchema.parse({
      id: record.id,
      name: record.name,
      scientificName: record.scientific_name ?? record.name,
      shortDescription: record.short_description ?? "Imported profile",
      lightEnvelope: {
        minLux: Number(record.min_lux),
        maxLux: Number(record.max_lux),
        preferredDirections: (record.preferred_directions ?? "east,south").split(",").map((direction) => direction.trim()),
        tolerancePercent: Number(record.tolerance_percent ?? 0.25)
      },
      isBeginnerFriendly: (record.is_beginner_friendly ?? "true").toLowerCase() === "true",
      isPetSafe: (record.is_pet_safe ?? "false").toLowerCase() === "true",
      productId: record.product_id,
      productPath: record.product_path,
      productImageURL: record.product_image_url || undefined
    })
  );
}
