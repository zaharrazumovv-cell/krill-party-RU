import type { Metadata } from "next";
import "./globals.css";
export const metadata: Metadata = { title: "Крилл — играй на грани", description: "Русскоязычная игра на эрудицию, скорость и редкие ответы." };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="ru"><body>{children}</body></html>; }
