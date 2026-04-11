import "./globals.css";
import Link from "next/link";
import type { ReactNode } from "react";

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>
        <main>
          <header className="topbar">
            <div>
              <h1 style={{ margin: 0 }}>Plant Circle Admin</h1>
              <p style={{ margin: "6px 0 0", color: "var(--muted)" }}>Indoor Advisor Curation and Review</p>
            </div>
            <nav className="tabs">
              <Link className="tab" href="/">Dashboard</Link>
              <Link className="tab" href="/plants">Plants</Link>
              <Link className="tab" href="/review">Review Queue</Link>
            </nav>
          </header>
          {children}
        </main>
      </body>
    </html>
  );
}
