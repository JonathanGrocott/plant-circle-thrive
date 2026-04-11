import { fetchReviewQueue } from "../../lib/api";

export default async function ReviewPage() {
  const queue = await fetchReviewQueue().catch(() => ({ items: [] }));

  return (
    <section className="panel">
      <h2>Review Queue</h2>
      <table className="table">
        <thead>
          <tr>
            <th>Plant</th>
            <th>Source</th>
            <th>Confidence</th>
            <th>Status</th>
            <th>Updated</th>
          </tr>
        </thead>
        <tbody>
          {queue.items.map((item) => (
            <tr key={item.id}>
              <td>{item.name}</td>
              <td>{item.source}</td>
              <td>{Math.round(item.confidenceScore * 100)}%</td>
              <td>
                <span className={`pill ${item.reviewStatus}`}>{item.reviewStatus}</span>
              </td>
              <td>{new Date(item.updatedAt).toLocaleString()}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}
