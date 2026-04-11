import Link from "next/link";
import { fetchCatalogPlants } from "../../lib/api";

export default async function PlantsPage() {
  const plants = await fetchCatalogPlants().catch(() => []);

  return (
    <section className="panel">
      <h2>Catalog Plants</h2>
      <table className="table">
        <thead>
          <tr>
            <th>Name</th>
            <th>Scientific</th>
            <th>Lux Range</th>
            <th>Directions</th>
            <th>Actions</th>
          </tr>
        </thead>
        <tbody>
          {plants.map((plant) => (
            <tr key={plant.id}>
              <td>{plant.name}</td>
              <td>{plant.scientificName}</td>
              <td>{Math.round(plant.lightEnvelope.minLux)}-{Math.round(plant.lightEnvelope.maxLux)}</td>
              <td>{plant.lightEnvelope.preferredDirections.join(", ")}</td>
              <td>
                <Link href={`/plants/${plant.id}`}>Edit</Link>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}
