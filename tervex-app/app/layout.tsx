import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "TERVEX — Meet builders. Make things happen.",
  description: "A collaboration network for developers, designers and founders. Find people, discover projects and build together.",
  applicationName: "TERVEX",
  openGraph: {
    title: "TERVEX — Meet builders. Make things happen.",
    description: "Discover collaborators, join projects and turn connections into real work.",
    type: "website"
  }
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
