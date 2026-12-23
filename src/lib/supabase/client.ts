"use client";
import { createBrowserClient } from "@supabase/ssr";
import type { Database } from "@/lib/supabase/database.types";
let client: ReturnType<typeof createBrowserClient<Database>> | undefined;
export function getSupabase() {
  if (client) return client;
  const url=process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key=process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if(!url||!key) throw new Error("Supabase env is missing. Copy .env.example to .env.local.");
  client=createBrowserClient<Database>(url,key);
  return client;
}
