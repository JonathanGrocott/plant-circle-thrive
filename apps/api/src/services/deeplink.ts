export function buildProductDeeplink(publicShopUrl: string, productPath: string, source = "advisor_ios") {
  const url = new URL(productPath, publicShopUrl);
  url.searchParams.set("utm_source", source);
  url.searchParams.set("utm_medium", "app");
  url.searchParams.set("utm_campaign", "indoor_advisor_v1");
  return url.toString();
}
