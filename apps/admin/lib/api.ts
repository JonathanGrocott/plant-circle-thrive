const API_BASE_URL = process.env.NEXT_PUBLIC_API_BASE_URL ?? "http://localhost:8080";

export interface AdminPlant {
  id: string;
  name: string;
  scientificName: string;
  reviewStatus: "pending" | "approved" | "rejected";
  confidenceScore: number;
  source: string;
  updatedAt: string;
  productPath: string;
}

export async function fetchCatalogPlants() {
  const response = await fetch(`${API_BASE_URL}/v1/catalog/plants`, { cache: "no-store" });
  if (!response.ok) {
    throw new Error("Failed to fetch catalog");
  }
  const payload = (await response.json()) as {
    plants: Array<{
      id: string;
      name: string;
      scientificName: string;
      shortDescription: string;
      lightEnvelope: { minLux: number; maxLux: number; preferredDirections: string[]; tolerancePercent: number };
      isBeginnerFriendly: boolean;
      isPetSafe: boolean;
      productId: string;
      productPath: string;
    }>;
  };

  return payload.plants;
}

export async function fetchReviewQueue(): Promise<{ items: AdminPlant[] }> {
  const response = await fetch(`${API_BASE_URL}/v1/admin/plants/review-queue`, { cache: "no-store" });
  if (!response.ok) {
    throw new Error("Failed to fetch review queue");
  }
  return response.json();
}

export async function fetchPlantVersions(id: string) {
  const response = await fetch(`${API_BASE_URL}/v1/admin/plants/${id}/versions`, { cache: "no-store" });
  if (!response.ok) {
    throw new Error("Failed to fetch versions");
  }
  return response.json() as Promise<{ versions: Array<{ id: string; actor: string; changeSummary: string; createdAt: string }> }>;
}

export async function updatePlant(id: string, payload: object) {
  const response = await fetch(`${API_BASE_URL}/v1/admin/plants/${id}`, {
    method: "PATCH",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload)
  });

  if (!response.ok) {
    throw new Error("Update failed");
  }

  return response.json();
}

export async function triggerImport(mode: "shopify" | "csv", csv?: string) {
  const response = await fetch(`${API_BASE_URL}/v1/admin/plants/import`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ mode, csv })
  });

  if (!response.ok) {
    throw new Error("Import failed");
  }

  return response.json();
}
