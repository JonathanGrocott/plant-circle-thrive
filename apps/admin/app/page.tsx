import { ImportPanel } from "../components/ImportPanel";
import { fetchReviewQueue } from "../lib/api";

export default async function DashboardPage() {
  const queue = await fetchReviewQueue().catch(() => ({ items: [] }));

  return (
    <div className="grid">
      <section className="panel" style={{ gridColumn: "span 5" }}>
        <h2>Review Queue</h2>
        <p style={{ color: "var(--muted)" }}>Profiles pending approval after Shopify inference.</p>
        <div className="card">
          <p style={{ margin: 0, fontSize: 36 }}>{queue.items.length}</p>
          <p style={{ margin: "6px 0 0", color: "var(--muted)" }}>Pending profiles</p>
        </div>
      </section>

      <section style={{ gridColumn: "span 7" }}>
        <ImportPanel />
      </section>
    </div>
  );
}
