import { notFound } from "next/navigation";
import { PlantEditorForm } from "../../../components/PlantEditorForm";
import { fetchCatalogPlants, fetchPlantVersions } from "../../../lib/api";

export default async function PlantDetailPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const plants = await fetchCatalogPlants().catch(() => []);
  const plant = plants.find((entry) => entry.id === id);

  if (!plant) {
    notFound();
  }

  const versions = await fetchPlantVersions(id).catch(() => ({ versions: [] }));

  return (
    <div className="grid">
      <div style={{ gridColumn: "span 8" }}>
        <PlantEditorForm initial={plant} />
      </div>
      <section className="panel" style={{ gridColumn: "span 4" }}>
        <h3>Version History</h3>
        {versions.versions.length === 0 && <p style={{ color: "var(--muted)" }}>No versions yet.</p>}
        {versions.versions.map((version) => (
          <div key={version.id} className="card" style={{ marginBottom: 8 }}>
            <strong>{version.actor}</strong>
            <p style={{ margin: "6px 0" }}>{version.changeSummary}</p>
            <small style={{ color: "var(--muted)" }}>{new Date(version.createdAt).toLocaleString()}</small>
          </div>
        ))}
      </section>
    </div>
  );
}
