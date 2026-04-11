import { env } from "../lib/env.js";

export interface ShopifyProductRecord {
  productId: string;
  title: string;
  handle: string;
  bodyHtml: string;
  tags: string[];
}

export async function fetchShopifyProducts(limit = 100): Promise<ShopifyProductRecord[]> {
  if (!env.SHOPIFY_ADMIN_ACCESS_TOKEN) {
    return [];
  }

  const endpoint = `https://${env.SHOPIFY_STORE_DOMAIN}/admin/api/${env.SHOPIFY_API_VERSION}/products.json?limit=${limit}&status=active`;

  const response = await fetch(endpoint, {
    headers: {
      "X-Shopify-Access-Token": env.SHOPIFY_ADMIN_ACCESS_TOKEN,
      "Content-Type": "application/json"
    }
  });

  if (!response.ok) {
    throw new Error(`Shopify request failed: ${response.status}`);
  }

  const data = (await response.json()) as {
    products: Array<{ id: number; title: string; handle: string; body_html: string; tags: string }>;
  };

  return data.products.map((product) => ({
    productId: String(product.id),
    title: product.title,
    handle: product.handle,
    bodyHtml: product.body_html ?? "",
    tags: product.tags ? product.tags.split(",").map((tag) => tag.trim()) : []
  }));
}

export function inferPlantProfileFromShopify(product: ShopifyProductRecord) {
  const tags = product.tags.map((tag) => tag.toLowerCase());
  const lowLight = tags.some((tag) => tag.includes("low-light"));
  const mediumLight = tags.some((tag) => tag.includes("medium-light"));
  const petSafe = tags.some((tag) => tag.includes("pet-safe"));
  const beginner = !tags.some((tag) => tag.includes("advanced"));

  const minLux = lowLight ? 300 : mediumLight ? 700 : 1200;
  const maxLux = lowLight ? 2200 : mediumLight ? 3200 : 5000;

  return {
    id: product.handle,
    name: product.title,
    scientificName: product.title,
    shortDescription: sanitizeDescription(product.bodyHtml),
    lightEnvelope: {
      minLux,
      maxLux,
      preferredDirections: ["east", "south"],
      tolerancePercent: 0.25
    },
    isBeginnerFriendly: beginner,
    isPetSafe: petSafe,
    productId: product.productId,
    productPath: `/products/${product.handle}`,
    source: "shopify_inferred",
    reviewStatus: "pending",
    confidenceScore: 0.62
  };
}

function sanitizeDescription(bodyHtml: string) {
  const stripped = bodyHtml.replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
  return stripped.slice(0, 180) || "Imported from Shopify catalog.";
}
