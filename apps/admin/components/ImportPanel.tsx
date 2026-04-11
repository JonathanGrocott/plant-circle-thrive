"use client";

import { useState } from "react";
import { triggerImport } from "../lib/api";

export function ImportPanel() {
  const [csv, setCsv] = useState("id,name,scientific_name,min_lux,max_lux,preferred_directions,tolerance_percent,is_beginner_friendly,is_pet_safe,product_id,product_path\n");
  const [message, setMessage] = useState("");

  async function runShopifyImport() {
    setMessage("Importing from Shopify...");
    try {
      const result = await triggerImport("shopify");
      setMessage(`Imported ${result.imported} Shopify records.`);
    } catch {
      setMessage("Shopify import failed.");
    }
  }

  async function runCsvImport() {
    setMessage("Importing CSV...");
    try {
      const result = await triggerImport("csv", csv);
      setMessage(`Imported ${result.imported} CSV records.`);
    } catch {
      setMessage("CSV import failed.");
    }
  }

  return (
    <div className="panel">
      <h2>Catalog Import</h2>
      <p style={{ color: "var(--muted)" }}>Use Shopify inference for rapid curation, or paste curated CSV for bulk updates.</p>
      <div style={{ display: "flex", gap: 10, marginBottom: 10 }}>
        <button onClick={runShopifyImport}>Run Shopify Import</button>
        <button className="secondary" onClick={runCsvImport}>Run CSV Import</button>
      </div>
      <label>CSV Payload</label>
      <textarea value={csv} rows={8} onChange={(event) => setCsv(event.target.value)} />
      <p>{message}</p>
    </div>
  );
}
