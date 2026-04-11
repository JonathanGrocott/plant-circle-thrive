import { describe, expect, it } from "vitest";
import { buildProductDeeplink } from "../src/services/deeplink.js";

describe("buildProductDeeplink", () => {
  it("adds attribution params", () => {
    const link = buildProductDeeplink("https://plantcircle.com", "/products/monstera");
    expect(link).toContain("utm_source=advisor_ios");
    expect(link).toContain("utm_campaign=indoor_advisor_v1");
  });
});
