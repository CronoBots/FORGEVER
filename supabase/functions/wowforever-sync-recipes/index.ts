// WOWFOREVER — recettes officielles de WoW Forever (API Blizzard, namespace static-forever-eu, fr_FR) :
// métier, catégorie, objet fabriqué et composants (avec quantités). Chaque passage traite un paquet de recettes,
// sauvegarde sa progression et se relance jusqu'à la fin de la liste.
import { createClient } from "npm:@supabase/supabase-js@2";

const NS = "static-forever-eu";
const API = "https://eu.api.blizzard.com";
const BUDGET_MS = 40_000;
const CONCURRENCY = 6;

const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

async function token(): Promise<string> {
  const id = Deno.env.get("BLIZZARD_CLIENT_ID")!, secret = Deno.env.get("BLIZZARD_CLIENT_SECRET")!;
  const r = await fetch("https://oauth.battle.net/token", {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(`${id}:${secret}`), "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
  });
  if (!r.ok) throw new Error(`token ${r.status}`);
  return (await r.json()).access_token;
}
async function api(path: string, tok: string, tries = 3): Promise<any> {
  const url = `${API}${path}${path.includes("?") ? "&" : "?"}namespace=${NS}&locale=fr_FR`;
  for (let i = 0; i < tries; i++) {
    const r = await fetch(url, { headers: { Authorization: `Bearer ${tok}` } });
    if (r.status === 429 || r.status >= 500) { await new Promise((s) => setTimeout(s, 800 * (i + 1))); continue; }
    if (r.status === 404) return null;
    if (!r.ok) throw new Error(`${r.status} ${path}`);
    return await r.json();
  }
  throw new Error(`retries ${path}`);
}

Deno.serve(async (req) => {
  const t0 = Date.now();
  const left = () => BUDGET_MS - (Date.now() - t0);
  const force = new URL(req.url).searchParams.get("force") === "1";
  const tok = await token();
  const { data: st } = await sb.from("wf_sync").select("cursor_id").eq("id", "recipes").single();
  let cursor = force ? 0 : (st?.cursor_id ?? 0);

  // Liste complète des recettes (métiers -> paliers -> catégories), triée par identifiant
  const list: { id: number; profession_id: number; profession: string; tier: string; category: string }[] = [];
  const idx = await api("/data/wow/profession/index", tok);
  for (const p of idx?.professions ?? []) {
    const prof = await api(`/data/wow/profession/${p.id}`, tok);
    for (const t of prof?.skill_tiers ?? []) {
      const tier = await api(`/data/wow/profession/${p.id}/skill-tier/${t.id}`, tok);
      for (const c of tier?.categories ?? []) for (const r of c.recipes ?? [])
        list.push({ id: r.id, profession_id: p.id, profession: p.name, tier: t.name, category: c.name });
    }
  }
  list.sort((a, b) => a.id - b.id);
  const todo = list.filter((r) => r.id > cursor);
  let done = 0;
  for (let i = 0; i < todo.length && left() > 5_000; i += CONCURRENCY) {
    const batch = todo.slice(i, i + CONCURRENCY);
    const rows = (await Promise.all(batch.map(async (m) => {
      const r = await api(`/data/wow/recipe/${m.id}`, tok).catch(() => null);
      if (!r) return null;
      return {
        ...m, name_fr: r.name ?? null,
        crafted_item: r.crafted_item?.id ?? r.alliance_crafted_item?.id ?? r.horde_crafted_item?.id ?? null,
        crafted_qty: r.crafted_quantity?.value ?? r.crafted_quantity?.minimum ?? 1,
        reagents: (r.reagents ?? []).map((x: any) => ({ id: x.reagent?.id, n: x.reagent?.name, q: x.quantity })),
        fetched_at: new Date().toISOString(),
      };
    }))).filter(Boolean);
    if (rows.length) { const { error } = await sb.from("wf_recipes").upsert(rows as any[], { onConflict: "id" }); if (error) throw error; }
    cursor = batch[batch.length - 1].id;
    done += batch.length;
  }
  const finished = !list.some((r) => r.id > cursor);
  const msg = `${list.length} recettes officielles, +${done} lues${finished ? " (terminé)" : ` (curseur ${cursor})`}`;
  await sb.from("wf_sync").update({ cursor_id: finished ? 0 : cursor, last_run_at: new Date().toISOString(), last_message: msg }).eq("id", "recipes");
  // Pas fini : on se relance (même autorisation)
  if (!finished) {
    // @ts-ignore EdgeRuntime existe sur Supabase
    EdgeRuntime.waitUntil(fetch(`${Deno.env.get("SUPABASE_URL")}/functions/v1/wowforever-sync-recipes`, {
      method: "POST", headers: { Authorization: req.headers.get("authorization") ?? "", apikey: req.headers.get("apikey") ?? "" },
    }).catch(() => {}));
  }
  return Response.json({ ok: true, msg });
});
