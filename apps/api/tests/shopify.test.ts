import { describe, expect, it } from "vitest";
import { fetchShopifyProducts, inferPlantProfileFromShopify, type ShopifyProductRecord } from "../src/services/shopify.js";

describe("Shopify rich catalog mapping", () => {
  it("maps metaobject sunlight, care, humidity, and pet-safety fields", () => {
    const product: ShopifyProductRecord = {
      productId: "123",
      title: "Hoya Test",
      handle: "hoya-test",
      bodyHtml: "<p>Easy care plant. Let the soil dry out between waterings.</p>",
      productType: "Home > All products > Plants",
      tags: ["Easy Care"],
      featuredImageUrl: "https://cdn.example.com/hoya.jpg",
      metafields: [
        {
          namespace: "shopify",
          key: "sunlight",
          type: "list.metaobject_reference",
          value: "[\"gid://shopify/Metaobject/1\"]",
          references: [{
            type: "shopify--sunlight",
            handle: "bright-indirect-light",
            displayName: "Bright Indirect Light",
            fields: [{ key: "label", type: "single_line_text_field", value: "Bright Indirect Light" }]
          }]
        },
        {
          namespace: "shopify",
          key: "plant-characteristics",
          type: "list.metaobject_reference",
          value: "[\"gid://shopify/Metaobject/2\"]",
          references: [{
            type: "shopify--plant-characteristics",
            handle: "non-toxic-to-pets",
            displayName: "Non-Toxic to Pets",
            fields: [{ key: "label", type: "single_line_text_field", value: "Non-Toxic to Pets" }]
          }]
        },
        {
          namespace: "custom",
          key: "humidity_needs",
          type: "single_line_text_field",
          value: "High"
        },
        {
          namespace: "custom",
          key: "plant_care_level",
          type: "list.single_line_text_field",
          value: "[\"Easy\"]"
        }
      ]
    };

    const profile = inferPlantProfileFromShopify(product);

    expect(profile.lightEnvelope).toMatchObject({
      minLux: 1100,
      maxLux: 4200
    });
    expect(profile.isPetSafe).toBe(true);
    expect(profile.productImageURL).toBe("https://cdn.example.com/hoya.jpg");
    expect(profile.careProfile).toMatchObject({
      careLevel: "easy",
      wateringIntervalDaysMin: 10,
      wateringIntervalDaysMax: 14,
      humidityPercentMin: 60,
      humidityPercentMax: 80
    });
    expect(profile.sourceMetadata.sunlightLabels).toEqual(["Bright Indirect Light"]);
    expect(profile.sourceMetadata.plantCharacteristicLabels).toEqual(["Non-Toxic to Pets"]);
  });

  it("excludes active non-plant products from live Shopify fetches", async () => {
    const originalFetch = globalThis.fetch;
    globalThis.fetch = (async () => new Response(JSON.stringify({
      data: {
        products: {
          edges: [
            {
              node: {
                legacyResourceId: "1",
                title: "Plant Care Book",
                handle: "plant-care-book",
                descriptionHtml: "",
                productType: "Books",
                tags: [],
                featuredImage: null,
                metafields: { edges: [] }
              }
            },
            {
              node: {
                legacyResourceId: "2",
                title: "Aglaonema",
                handle: "aglaonema",
                descriptionHtml: "",
                productType: "Home > All products > Plants",
                tags: ["All plants"],
                featuredImage: null,
                metafields: { edges: [] }
              }
            }
          ]
        }
      }
    }), { status: 200 })) as typeof fetch;

    try {
      const products = await fetchShopifyProducts(10);
      expect(products.map((product) => product.handle)).toEqual(["aglaonema"]);
    } finally {
      globalThis.fetch = originalFetch;
    }
  });
});
