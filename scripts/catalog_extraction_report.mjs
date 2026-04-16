#!/usr/bin/env node

const STOREFRONT_BASE_URL = "https://plantcircle.com";
const PAGE_SIZE = 100;
const MAX_PAGES_SAFETY = 60;

const excludedTitleTerms = [
  "bundle", "set", "duo", "trio", "soil", "potting soil", "soil mix",
  "pot", "cachepot", "planter", "watering can", "packaging", "moss mat",
  "capsules", "substrate", "bark", "fibre", "fiber", "balcony", "outdoor",
  "garden", "perennial", "tuber", "herb", "window box", "shears",
  "support pole", "plant saucer", "saucer", "mister", "sprayer",
  "grow light", "soltech", "fertilizer", "fertiliser"
];

const indoorPlantTerms = [
  "monstera", "philodendron", "alocasia", "anthurium", "ficus", "pachira",
  "ctenanthe", "goeppertia", "calathea", "maranta", "epipremnum", "zamioculcas",
  "zz plant", "sansevieria", "dracaena", "tillandsia", "strelitzia", "beaucarnea",
  "aeschynanthus", "aglaonema", "scindapsus", "hoya", "syngonium", "begonia",
  "peperomia", "pilea", "rhipsalis", "ceropegia", "tradescantia", "spathiphyllum",
  "chlorophytum", "yucca", "fern", "indoor plant", "houseplant", "palm"
];

function toPlainText(html = "") {
  return html
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;/g, " ")
    .replace(/&amp;/g, "&")
    .replace(/\s+/g, " ")
    .trim();
}

function searchableText(product) {
  const tags = Array.isArray(product.tags)
    ? product.tags
    : String(product.tags || "").split(",").map((v) => v.trim());
  return [product.title, product.handle, product.body_html, ...tags].join(" ").toLowerCase();
}

function shouldInclude(product) {
  const haystack = searchableText(product);
  const tags = Array.isArray(product.tags)
    ? product.tags
    : String(product.tags || "").split(",").map((v) => v.trim());
  const exclusionHaystack = [product.title, product.handle, ...tags].join(" ").toLowerCase();
  return indoorPlantTerms.some((t) => haystack.includes(t))
    && !excludedTitleTerms.some((t) => exclusionHaystack.includes(t));
}

function inferLightSignal(text) {
  return /(low light|shade|dark corner|medium indirect|filtered light|bright indirect|indirect light|direct sun|full sun|sunny spot)/i.test(text);
}

function inferWateringIntervalDays(text, plainText) {
  if (/every week|once a week|weekly/i.test(text)) return [7, 7];
  if (/every two weeks|biweekly/i.test(text)) return [14, 14];
  if (/keep soil moist|consistently moist/i.test(text)) return [3, 5];
  if (/moderate watering|water moderately/i.test(text)) return [7, 10];
  if (/minimal water needs|low water needs|water sparingly/i.test(text)) return [12, 18];
  if (/let the soil dry out|allow soil to dry/i.test(text)) return [10, 14];
  if (/dry out between waterings|dry between waterings/i.test(text)) return [7, 12];
  if (/water when the top .* dry/i.test(text)) return [7, 10];
  if (/water deeply when the top .* dry/i.test(text)) return [7, 12];

  const rangePattern = /(?:water|soak|mist)(?:ing)?(?:\s+\w+){0,6}\s+every\s+(\d{1,2})\s*(?:-|to|–)\s*(\d{1,2})\s*(day|days|week|weeks)/i;
  const singlePattern = /(?:water|soak|mist)(?:ing)?(?:\s+\w+){0,6}\s+every\s+(\d{1,2})\s*(day|days|week|weeks)/i;
  let match = plainText.match(rangePattern);
  if (match) {
    const min = Number(match[1]);
    const max = Number(match[2]);
    const mult = match[3].toLowerCase().startsWith("week") ? 7 : 1;
    return [min * mult, max * mult];
  }

  match = plainText.match(singlePattern);
  if (match) {
    const value = Number(match[1]);
    const mult = match[2].toLowerCase().startsWith("week") ? 7 : 1;
    return [value * mult, value * mult];
  }

  return null;
}

function inferHumidityRange(text, plainText) {
  if (/high humidity|loves humidity/i.test(text)) return [60, 80];
  if (/moderate to high humidity/i.test(text)) return [45, 75];
  if (/moderate humidity/i.test(text)) return [40, 60];
  if (/higher humidity helps|extra humidity/i.test(text)) return [50, 75];
  if (/prefers humidity|preference for humidity|thrives in humidity|humid environment/i.test(text)) return [50, 75];
  if (/average room humidity|normal room humidity/i.test(text)) return [35, 55];

  const regex = /(\d{2})\s*(?:-|to|–)\s*(\d{2})\s*%/gi;
  let match;
  while ((match = regex.exec(plainText))) {
    const idx = match.index;
    const context = plainText.slice(Math.max(0, idx - 30), idx + 30).toLowerCase();
    if (context.includes("humidity") || context.includes("rh")) {
      return [Number(match[1]), Number(match[2])];
    }
  }
  return null;
}

function inferTemperatureRangeCelsius(text, plainText) {
  if (/room temperature/i.test(text)) return [18, 26];
  let match = plainText.match(/(?:above|over)\s+(\d{1,2})\s*°?\s*c/i);
  if (match) return [Number(match[1]), Number(match[1]) + 10];
  match = plainText.match(/(?:above|over)\s+(\d{2,3})\s*°?\s*f/i);
  if (match) {
    const minC = ((Number(match[1]) - 32) * 5) / 9;
    return [Number(minC.toFixed(1)), Number((minC + 10).toFixed(1))];
  }
  match = plainText.match(/(\d{1,2})\s*(?:-|to|–)\s*(\d{1,2})\s*°?\s*c/i);
  if (match) return [Number(match[1]), Number(match[2])];
  match = plainText.match(/(\d{2,3})\s*(?:-|to|–)\s*(\d{2,3})\s*°?\s*f/i);
  if (match) {
    const minC = ((Number(match[1]) - 32) * 5) / 9;
    const maxC = ((Number(match[2]) - 32) * 5) / 9;
    return [Number(minC.toFixed(1)), Number(maxC.toFixed(1))];
  }
  return null;
}

function inferCareLevel(text) {
  if (/(advanced|experienced grower|expert|challenging|finicky|high maintenance)/i.test(text)) return "advanced";
  if (/(beginner|easy care|easy-care|low maintenance|low-maintenance|resilient)/i.test(text)) return "easy";
  return "moderate";
}

async function fetchStorefrontProducts() {
  const allProducts = [];
  for (let page = 1; page <= MAX_PAGES_SAFETY; page += 1) {
    const url = new URL("/products.json", STOREFRONT_BASE_URL);
    url.searchParams.set("limit", String(PAGE_SIZE));
    url.searchParams.set("page", String(page));
    const response = await fetch(url);
    if (!response.ok) break;
    const payload = await response.json();
    if (!Array.isArray(payload.products) || payload.products.length === 0) break;
    allProducts.push(...payload.products);
    if (payload.products.length < PAGE_SIZE) break;
  }
  return allProducts;
}

function pct(numerator, denominator) {
  if (!denominator) return "0.0%";
  return `${((numerator / denominator) * 100).toFixed(1)}%`;
}

async function main() {
  const products = await fetchStorefrontProducts();
  const included = products.filter(shouldInclude);
  const rows = included.map((product) => {
    const searchable = searchableText(product);
    const plainText = toPlainText(product.body_html);
    const hasDescription = plainText.length > 20;
    const watering = inferWateringIntervalDays(searchable, plainText);
    const humidity = inferHumidityRange(searchable, plainText);
    const temperature = inferTemperatureRangeCelsius(searchable, plainText);
    const careLevel = inferCareLevel(searchable);
    const explicitLight = inferLightSignal(searchable);
    const signals = [Boolean(watering), Boolean(humidity), Boolean(temperature), careLevel !== "moderate"];
    const structuredSignalCount = signals.filter(Boolean).length;
    return {
      handle: product.handle,
      title: product.title,
      explicitLight,
      watering: Boolean(watering),
      humidity: Boolean(humidity),
      temperature: Boolean(temperature),
      careLevel,
      hasDescription,
      structuredSignalCount
    };
  });

  const withDescription = rows.filter((r) => r.hasDescription);
  const coverage = {
    totalProducts: products.length,
    indoorIncluded: included.length,
    withDescription: withDescription.length,
    explicitLight: rows.filter((r) => r.explicitLight).length,
    watering: rows.filter((r) => r.watering).length,
    humidity: rows.filter((r) => r.humidity).length,
    temperature: rows.filter((r) => r.temperature).length,
    nonModerateCareLevel: rows.filter((r) => r.careLevel !== "moderate").length,
    twoPlusSignals: rows.filter((r) => r.structuredSignalCount >= 2).length,
    explicitLightWithDescription: withDescription.filter((r) => r.explicitLight).length,
    wateringWithDescription: withDescription.filter((r) => r.watering).length,
    humidityWithDescription: withDescription.filter((r) => r.humidity).length,
    temperatureWithDescription: withDescription.filter((r) => r.temperature).length,
    twoPlusSignalsWithDescription: withDescription.filter((r) => r.structuredSignalCount >= 2).length
  };

  console.log("Catalog Extraction Coverage");
  console.log(JSON.stringify({
    counts: coverage,
    percentages: {
      indoorIncludedFromRaw: pct(coverage.indoorIncluded, coverage.totalProducts),
      hasDescription: pct(coverage.withDescription, coverage.indoorIncluded),
      explicitLight: pct(coverage.explicitLight, coverage.indoorIncluded),
      watering: pct(coverage.watering, coverage.indoorIncluded),
      humidity: pct(coverage.humidity, coverage.indoorIncluded),
      temperature: pct(coverage.temperature, coverage.indoorIncluded),
      nonModerateCareLevel: pct(coverage.nonModerateCareLevel, coverage.indoorIncluded),
      twoPlusSignals: pct(coverage.twoPlusSignals, coverage.indoorIncluded),
      explicitLight_withDescription: pct(coverage.explicitLightWithDescription, coverage.withDescription),
      watering_withDescription: pct(coverage.wateringWithDescription, coverage.withDescription),
      humidity_withDescription: pct(coverage.humidityWithDescription, coverage.withDescription),
      temperature_withDescription: pct(coverage.temperatureWithDescription, coverage.withDescription),
      twoPlusSignals_withDescription: pct(coverage.twoPlusSignalsWithDescription, coverage.withDescription)
    },
    lowSignalSamples: rows
      .filter((r) => r.structuredSignalCount === 0)
      .slice(0, 15)
      .map((r) => ({ handle: r.handle, title: r.title }))
  }, null, 2));
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
