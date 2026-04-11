"use client";

import { useMemo, useState } from "react";
import { updatePlant } from "../lib/api";

interface PlantEditorFormProps {
  initial: {
    id: string;
    name: string;
    scientificName: string;
    shortDescription: string;
    lightEnvelope: { minLux: number; maxLux: number; preferredDirections: string[]; tolerancePercent: number };
    isBeginnerFriendly: boolean;
    isPetSafe: boolean;
    productId: string;
    productPath: string;
  };
}

export function PlantEditorForm({ initial }: PlantEditorFormProps) {
  const [name, setName] = useState(initial.name);
  const [scientificName, setScientificName] = useState(initial.scientificName);
  const [shortDescription, setShortDescription] = useState(initial.shortDescription);
  const [minLux, setMinLux] = useState(initial.lightEnvelope.minLux);
  const [maxLux, setMaxLux] = useState(initial.lightEnvelope.maxLux);
  const [directions, setDirections] = useState(initial.lightEnvelope.preferredDirections.join(","));
  const [status, setStatus] = useState<"pending" | "approved" | "rejected">("approved");
  const [message, setMessage] = useState<string>("");

  const confidence = useMemo(() => {
    const spread = maxLux - minLux;
    const baseline = spread > 3500 ? 0.55 : spread > 2500 ? 0.68 : 0.82;
    return Number(baseline.toFixed(2));
  }, [maxLux, minLux]);

  async function onSubmit() {
    setMessage("Saving...");
    try {
      await updatePlant(initial.id, {
        actor: "admin-ui",
        changeSummary: "Updated from admin UI",
        profile: {
          id: initial.id,
          name,
          scientificName,
          shortDescription,
          lightEnvelope: {
            minLux: Number(minLux),
            maxLux: Number(maxLux),
            preferredDirections: directions.split(",").map((value) => value.trim()).filter(Boolean),
            tolerancePercent: initial.lightEnvelope.tolerancePercent
          },
          isBeginnerFriendly: initial.isBeginnerFriendly,
          isPetSafe: initial.isPetSafe,
          productId: initial.productId,
          productPath: initial.productPath,
          source: "curated",
          reviewStatus: status,
          confidenceScore: confidence
        }
      });
      setMessage("Saved.");
    } catch {
      setMessage("Failed to save.");
    }
  }

  return (
    <div className="panel">
      <h2>Edit Plant</h2>
      <div className="grid">
        <div style={{ gridColumn: "span 6" }}>
          <label>Name</label>
          <input value={name} onChange={(event) => setName(event.target.value)} />
        </div>
        <div style={{ gridColumn: "span 6" }}>
          <label>Scientific Name</label>
          <input value={scientificName} onChange={(event) => setScientificName(event.target.value)} />
        </div>
        <div style={{ gridColumn: "span 12" }}>
          <label>Short Description</label>
          <textarea value={shortDescription} rows={3} onChange={(event) => setShortDescription(event.target.value)} />
        </div>
        <div style={{ gridColumn: "span 3" }}>
          <label>Min Lux</label>
          <input type="number" value={minLux} onChange={(event) => setMinLux(Number(event.target.value))} />
        </div>
        <div style={{ gridColumn: "span 3" }}>
          <label>Max Lux</label>
          <input type="number" value={maxLux} onChange={(event) => setMaxLux(Number(event.target.value))} />
        </div>
        <div style={{ gridColumn: "span 6" }}>
          <label>Preferred Directions</label>
          <input value={directions} onChange={(event) => setDirections(event.target.value)} placeholder="east,south" />
        </div>
        <div style={{ gridColumn: "span 6" }}>
          <label>Review Status</label>
          <select value={status} onChange={(event) => setStatus(event.target.value as typeof status)}>
            <option value="pending">Pending</option>
            <option value="approved">Approved</option>
            <option value="rejected">Rejected</option>
          </select>
        </div>
      </div>

      <div style={{ marginTop: 14, display: "flex", gap: 10, alignItems: "center" }}>
        <button onClick={onSubmit}>Save Profile</button>
        <span>{message}</span>
      </div>
    </div>
  );
}
