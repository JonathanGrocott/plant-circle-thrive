import { env } from "../lib/env.js";
import type { PlantProfileInput } from "../lib/schemas.js";

type CareLevel = "easy" | "moderate" | "advanced";

interface ShopifyMetaobjectReference {
  type: string;
  handle: string;
  displayName: string;
  fields: Array<{ key: string; type: string; value: string | null }>;
}

interface ShopifyMetafield {
  namespace: string;
  key: string;
  type: string;
  value: string | null;
  references?: ShopifyMetaobjectReference[];
}

export interface ShopifyProductRecord {
  productId: string;
  title: string;
  handle: string;
  bodyHtml: string;
  productType: string;
  tags: string[];
  featuredImageUrl?: string;
  metafields: ShopifyMetafield[];
}

export interface InferredPlantProfile extends PlantProfileInput {
  source: string;
  reviewStatus: string;
  confidenceScore: number;
  sourceMetadata: {
    shopifyMetafields: Record<string, unknown>;
    sunlightLabels: string[];
    plantCharacteristicLabels: string[];
    suitableSpaceLabels: string[];
    plantNameLabels: string[];
  };
}

export async function fetchShopifyProducts(limit = 100): Promise<ShopifyProductRecord[]> {
  if (!env.SHOPIFY_ADMIN_ACCESS_TOKEN) {
    return [];
  }

  const query = `#graphql
    query ProductCatalog($first: Int!) {
      products(first: $first, query: "status:active") {
        edges {
          node {
            legacyResourceId
            title
            handle
            descriptionHtml
            productType
            tags
            featuredImage {
              url
            }
            metafields(first: 80) {
              edges {
                node {
                  namespace
                  key
                  type
                  value
                  references(first: 20) {
                    edges {
                      node {
                        __typename
                        ... on Metaobject {
                          type
                          handle
                          displayName
                          fields {
                            key
                            type
                            value
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  `;

  const data = await shopifyGraphQL<{
    products: {
      edges: Array<{
        node: {
          legacyResourceId: string;
          title: string;
          handle: string;
          descriptionHtml: string | null;
          productType: string | null;
          tags: string[];
          featuredImage: { url: string } | null;
          metafields: {
            edges: Array<{
              node: {
                namespace: string;
                key: string;
                type: string;
                value: string | null;
                references: {
                  edges: Array<{
                    node:
                      | {
                          __typename: "Metaobject";
                          type: string;
                          handle: string;
                          displayName: string;
                          fields: Array<{ key: string; type: string; value: string | null }>;
                        }
                      | { __typename: string };
                  }>;
                } | null;
              };
            }>;
          };
        };
      }>;
    };
  }>(query, { first: Math.min(Math.max(limit, 1), 250) });

  return data.products.edges
    .map(({ node }) => ({
      productId: node.legacyResourceId,
      title: node.title,
      handle: node.handle,
      bodyHtml: node.descriptionHtml ?? "",
      productType: node.productType ?? "",
      tags: node.tags,
      featuredImageUrl: node.featuredImage?.url,
      metafields: node.metafields.edges.map(({ node: metafield }) => ({
        namespace: metafield.namespace,
        key: metafield.key,
        type: metafield.type,
        value: metafield.value,
        references: metafield.references?.edges.flatMap(({ node: reference }) => {
          if (reference.__typename !== "Metaobject" || !("type" in reference)) {
            return [];
          }

          return [{
            type: reference.type,
            handle: reference.handle,
            displayName: reference.displayName,
            fields: reference.fields
          }];
        }) ?? []
      }))
    }))
    .filter(shouldIncludePlantProduct);
}

export function inferPlantProfileFromShopify(product: ShopifyProductRecord): InferredPlantProfile {
  const metafields = metafieldMap(product.metafields);
  const text = searchableText(product);
  const sunlightLabels = referenceLabels(metafields["shopify.sunlight"]);
  const plantCharacteristicLabels = referenceLabels(metafields["shopify.plant-characteristics"]);
  const suitableSpaceLabels = referenceLabels(metafields["shopify.suitable-space"]);
  const plantNameLabels = referenceLabels(metafields["shopify.plant-name"]);
  const lightEnvelope = inferLightEnvelope([...sunlightLabels, ...product.tags, text]);
  const careProfile = inferCareProfile({
    text,
    humidityNeed: stringValue(metafields["custom.humidity_needs"]),
    careLevel: listValue(metafields["custom.plant_care_level"])[0],
    sunlightLabels,
    suitableSpaceLabels
  });
  const sourceSignalCount = [
    sunlightLabels.length > 0,
    Boolean(metafields["custom.humidity_needs"]),
    Boolean(metafields["custom.plant_care_level"]),
    Boolean(metafields["custom.pet_friendly"]),
    plantCharacteristicLabels.length > 0,
    Boolean(product.featuredImageUrl)
  ].filter(Boolean).length;

  return {
    id: product.handle,
    name: product.title,
    scientificName: inferScientificName(product, plantNameLabels),
    shortDescription: sanitizeDescription(stringValue(metafields["custom.short_description"]) ?? product.bodyHtml),
    lightEnvelope,
    isBeginnerFriendly: careProfile?.careLevel === "easy" || hasAny(text, ["easy care", "easy-care", "beginner", "low maintenance"]),
    isPetSafe: inferPetSafety(metafields["custom.pet_friendly"], plantCharacteristicLabels, text),
    productId: product.productId,
    productPath: `/products/${product.handle}`,
    productImageURL: product.featuredImageUrl,
    careProfile,
    source: "shopify_rich",
    reviewStatus: sourceSignalCount >= 3 ? "approved" : "pending",
    confidenceScore: Math.min(0.96, 0.58 + (sourceSignalCount * 0.06)),
    sourceMetadata: {
      shopifyMetafields: compactMetafields(metafields),
      sunlightLabels,
      plantCharacteristicLabels,
      suitableSpaceLabels,
      plantNameLabels
    }
  };
}

async function shopifyGraphQL<T>(query: string, variables: Record<string, unknown>) {
  const endpoint = `https://${env.SHOPIFY_STORE_DOMAIN}/admin/api/${env.SHOPIFY_API_VERSION}/graphql.json`;
  const response = await fetch(endpoint, {
    method: "POST",
    headers: {
      "X-Shopify-Access-Token": env.SHOPIFY_ADMIN_ACCESS_TOKEN ?? "",
      "Content-Type": "application/json"
    },
    body: JSON.stringify({ query, variables })
  });

  if (!response.ok) {
    throw new Error(`Shopify GraphQL request failed: ${response.status}`);
  }

  const payload = await response.json() as { data?: T; errors?: Array<{ message: string }> };
  if (payload.errors?.length) {
    throw new Error(`Shopify GraphQL error: ${payload.errors.map((error) => error.message).join("; ")}`);
  }
  if (!payload.data) {
    throw new Error("Shopify GraphQL response did not include data");
  }

  return payload.data;
}

function metafieldMap(metafields: ShopifyMetafield[]) {
  return Object.fromEntries(metafields.map((metafield) => [`${metafield.namespace}.${metafield.key}`, metafield]));
}

function shouldIncludePlantProduct(product: ShopifyProductRecord) {
  const searchable = `${product.title} ${product.handle} ${product.productType} ${product.tags.join(" ")}`.toLowerCase();
  const excludedTerms = [
    "book",
    "bundle",
    "potting soil",
    "soil mix",
    "cachepot",
    "planter",
    "watering can",
    "fertilizer",
    "fertiliser",
    "grow light",
    "support pole",
    "saucer",
    "substrate"
  ];
  if (excludedTerms.some((term) => searchable.includes(term))) {
    return false;
  }

  return product.productType.toLowerCase().includes("plants")
    || product.tags.some((tag) => ["all plants", "aroids", "easy care"].includes(tag.toLowerCase()))
    || product.metafields.some((metafield) =>
      metafield.namespace === "shopify"
        && ["sunlight", "plant-name", "plant-class", "plant-characteristics"].includes(metafield.key)
    );
}

function compactMetafields(metafields: Record<string, ShopifyMetafield>) {
  const ignoredNamespaces = ["global", "judgeme", "yoast_seo", "seo"];
  return Object.fromEntries(
    Object.entries(metafields)
      .filter(([, metafield]) => !ignoredNamespaces.includes(metafield.namespace))
      .map(([key, metafield]) => [
        key,
        {
          type: metafield.type,
          value: metafield.value,
          references: metafield.references?.map((reference) => reference.displayName)
        }
      ])
  );
}

function referenceLabels(metafield?: ShopifyMetafield) {
  return metafield?.references?.map((reference) =>
    reference.fields.find((field) => field.key === "label")?.value ?? reference.displayName
  ).filter(Boolean) as string[] ?? [];
}

function listValue(metafield?: ShopifyMetafield) {
  if (!metafield?.value) {
    return [];
  }

  try {
    const parsed = JSON.parse(metafield.value) as unknown;
    return Array.isArray(parsed) ? parsed.map(String) : [String(parsed)];
  } catch {
    return [metafield.value];
  }
}

function stringValue(metafield?: ShopifyMetafield) {
  return metafield?.value?.trim() || undefined;
}

function inferLightEnvelope(signals: string[]) {
  const normalizedSignals = signals.map((signal) => signal.toLowerCase());
  const normalized = normalizedSignals.join(" ");
  const envelopes = [];

  if (hasAny(normalized, ["low light", "shade", "dark corner"])) {
    envelopes.push({
      minLux: 250,
      maxLux: 1800,
      preferredDirections: ["north", "east", "west", "northwest"],
      tolerancePercent: 0.35
    });
  }
  if (hasAny(normalized, ["medium indirect", "medium light", "filtered light", "bright to medium"])) {
    envelopes.push({
      minLux: 700,
      maxLux: 2600,
      preferredDirections: ["north", "east", "west", "northeast", "northwest"],
      tolerancePercent: 0.26
    });
  }
  if (hasAny(normalized, ["bright indirect", "indirect light", "avoid direct sunlight"])) {
    envelopes.push({
      minLux: 1100,
      maxLux: 4200,
      preferredDirections: ["east", "south", "southeast", "southwest"],
      tolerancePercent: 0.22
    });
  }
  if (
    normalizedSignals.some((signal) => ["direct light", "full sun"].includes(signal.trim()))
      || hasAny(normalized, ["direct sun", "sunny spot"])
  ) {
    envelopes.push({
      minLux: 2200,
      maxLux: 6500,
      preferredDirections: ["south", "southeast", "southwest", "west"],
      tolerancePercent: 0.18
    });
  }

  if (!envelopes.length) {
    return {
      minLux: 650,
      maxLux: 2600,
      preferredDirections: ["north", "east", "west", "northeast", "northwest"],
      tolerancePercent: 0.28
    };
  }

  return {
    minLux: Math.min(...envelopes.map((envelope) => envelope.minLux)),
    maxLux: Math.max(...envelopes.map((envelope) => envelope.maxLux)),
    preferredDirections: [...new Set(envelopes.flatMap((envelope) => envelope.preferredDirections))],
    tolerancePercent: Math.max(...envelopes.map((envelope) => envelope.tolerancePercent))
  };
}

function inferCareProfile(input: {
  text: string;
  humidityNeed?: string;
  careLevel?: string;
  sunlightLabels: string[];
  suitableSpaceLabels: string[];
}) {
  const careLevel = normalizeCareLevel(input.careLevel) ?? inferCareLevel(input.text);
  const humidity = inferHumidityRange(input.humidityNeed, input.text);
  const watering = inferWateringIntervalDays(input.text);
  const notes = inferCareNotes(input.text, input.sunlightLabels, input.suitableSpaceLabels);
  const signalCount = [
    Boolean(input.careLevel),
    Boolean(humidity),
    Boolean(watering),
    input.sunlightLabels.length > 0,
    notes.length > 0
  ].filter(Boolean).length;

  return {
    careLevel,
    wateringIntervalDaysMin: watering?.[0] ?? null,
    wateringIntervalDaysMax: watering?.[1] ?? null,
    humidityPercentMin: humidity?.[0] ?? null,
    humidityPercentMax: humidity?.[1] ?? null,
    temperatureCelsiusMin: null,
    temperatureCelsiusMax: null,
    careNotes: notes,
    extractionConfidence: Math.min(0.96, 0.42 + (signalCount * 0.12))
  };
}

function normalizeCareLevel(value?: string): CareLevel | undefined {
  const normalized = value?.toLowerCase();
  if (!normalized) {
    return undefined;
  }
  if (hasAny(normalized, ["easy", "beginner", "low"])) {
    return "easy";
  }
  if (hasAny(normalized, ["advanced", "expert", "difficult"])) {
    return "advanced";
  }
  if (hasAny(normalized, ["moderate", "medium"])) {
    return "moderate";
  }
  return undefined;
}

function inferCareLevel(text: string): CareLevel {
  if (hasAny(text, ["advanced", "experienced grower", "expert", "challenging", "finicky", "high maintenance"])) {
    return "advanced";
  }
  if (hasAny(text, ["beginner", "easy care", "easy-care", "low maintenance", "resilient", "minimal care"])) {
    return "easy";
  }
  return "moderate";
}

function inferHumidityRange(value: string | undefined, text: string): [number, number] | undefined {
  const normalized = `${value ?? ""} ${text}`.toLowerCase();
  if (hasAny(normalized, ["high humidity", "loves humidity", "humid environment"]) || value?.toLowerCase() === "high") {
    return [60, 80];
  }
  if (hasAny(normalized, ["medium", "moderate humidity", "average room humidity"]) || value?.toLowerCase() === "medium") {
    return [40, 60];
  }
  if (value?.toLowerCase() === "low") {
    return [30, 45];
  }
  return undefined;
}

function inferWateringIntervalDays(text: string): [number, number] | undefined {
  const normalized = text.toLowerCase();
  if (hasAny(normalized, ["every week", "once a week", "weekly"])) {
    return [7, 7];
  }
  if (hasAny(normalized, ["every two weeks", "biweekly"])) {
    return [14, 14];
  }
  if (hasAny(normalized, ["keep soil moist", "consistently moist"])) {
    return [3, 5];
  }
  if (hasAny(normalized, ["minimal water needs", "low water needs", "water sparingly"])) {
    return [12, 18];
  }
  if (hasAny(normalized, ["let the soil dry out", "allow soil to dry"])) {
    return [10, 14];
  }
  if (hasAny(normalized, ["dry out between waterings", "dry between waterings"])) {
    return [7, 12];
  }
  return undefined;
}

function inferCareNotes(text: string, sunlightLabels: string[], suitableSpaceLabels: string[]) {
  const notes = new Set<string>();
  if (sunlightLabels.length) {
    notes.add(`Shopify sunlight profile: ${sunlightLabels.join(", ")}.`);
  }
  if (suitableSpaceLabels.length) {
    notes.add(`Suitable spaces include ${suitableSpaceLabels.slice(0, 4).join(", ")}.`);
  }
  if (text.includes("avoid direct sunlight")) {
    notes.add("Avoid harsh direct sunlight.");
  }
  if (text.includes("well-draining")) {
    notes.add("Use well-draining potting mix.");
  }
  if (text.includes("let the soil dry")) {
    notes.add("Allow the top layer of soil to dry between waterings.");
  }
  return [...notes].slice(0, 4);
}

function inferPetSafety(petFriendly: ShopifyMetafield | undefined, characteristicLabels: string[], text: string) {
  const directValue = petFriendly?.value?.toLowerCase();
  if (directValue === "true") {
    return true;
  }
  if (directValue === "false") {
    return false;
  }

  const labels = characteristicLabels.join(" ").toLowerCase();
  if (labels.includes("non-toxic")) {
    return true;
  }
  if (labels.includes("toxic")) {
    return false;
  }

  if (hasAny(text, ["not pet-safe", "not pet safe", "toxic to pets", "toxic"])) {
    return false;
  }
  return hasAny(text, ["pet-safe", "pet safe", "non-toxic"]);
}

function inferScientificName(product: ShopifyProductRecord, plantNameLabels: string[]) {
  const plainText = sanitizeDescription(product.bodyHtml);
  for (const marker of ["Botanical Name:", "Latin name:", "Scientific name:"]) {
    const index = plainText.toLowerCase().indexOf(marker.toLowerCase());
    if (index >= 0) {
      const value = plainText.slice(index + marker.length).split(/[.\n]/)[0]?.trim();
      if (value) {
        return value;
      }
    }
  }

  return plantNameLabels[0] ?? product.title;
}

function searchableText(product: ShopifyProductRecord) {
  return [
    product.title,
    product.handle,
    product.productType,
    product.tags.join(" "),
    sanitizeDescription(product.bodyHtml),
    ...product.metafields.flatMap((metafield) => [
      metafield.value ?? "",
      ...(metafield.references?.map((reference) => reference.displayName) ?? [])
    ])
  ].join(" ").toLowerCase();
}

function sanitizeDescription(bodyHtml: string) {
  const withoutTags = bodyHtml.replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
  return withoutTags.slice(0, 240) || "Imported from Shopify catalog.";
}

function hasAny(text: string, needles: string[]) {
  return needles.some((needle) => text.includes(needle));
}
