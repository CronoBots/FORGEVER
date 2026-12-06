// WOWFOREVER — noms français officiels (API Blizzard, namespace WoW Forever, locale fr_FR) des zones, PNJ, quêtes
// et réputations cités dans les sources des objets, et conditions d'obtention des quêtes (niveau minimal).
// Table wf_names(kind, id, name_fr, extra). Chaque appel traite un lot puis se relance jusqu'à ce que tout soit traduit.
// ?probe=/data/wow/... renvoie la réponse brute de l'API (lecture seule, pour vérifier un format).
import { createClient } from "npm:@supabase/supabase-js@2";

const API = "https://eu.api.blizzard.com";
const NS = "static-forever-eu";
const BUDGET_MS = 100_000;
const CONCURRENCY = 8;

let cached: { tok: string; exp: number } | null = null;
async function token(): Promise<string> {
  if (cached && cached.exp > Date.now()) return cached.tok;
  const r = await fetch("https://oauth.battle.net/token", {
    method: "POST",
    headers: {
      Authorization: "Basic " + btoa(`${Deno.env.get("BLIZZARD_CLIENT_ID")}:${Deno.env.get("BLIZZARD_CLIENT_SECRET")}`),
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: "grant_type=client_credentials",
  });
  if (!r.ok) throw new Error(`token ${r.status}`);
  const j = await r.json();
  cached = { tok: j.access_token, exp: Date.now() + (j.expires_in - 60) * 1000 };
  return cached.tok;
}
async function api(path: string, tok: string, ns = NS): Promise<any> {
  const r = await fetch(`${API}${path}${path.includes("?") ? "&" : "?"}namespace=${ns}&locale=fr_FR`, { headers: { Authorization: `Bearer ${tok}` } });
  if (r.status === 404) return null;
  if (!r.ok) throw new Error(`${path} ${r.status}`);
  return await r.json();
}

Deno.serve(async (req) => {
  const t0 = Date.now();
  const left = () => BUDGET_MS - (Date.now() - t0);
  const u = new URL(req.url);
  const tok = await token();
  const probe = u.searchParams.get("probe");
  if (probe) {
    if (!probe.startsWith("/data/wow/")) return Response.json({ error: "probe : /data/wow/… seulement" }, { status: 400 });
    return Response.json(await api(probe, tok, u.searchParams.get("ns") ?? NS));
  }
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const now = new Date().toISOString();
  const rows: any[] = [];
  const flush = async () => {
    if (!rows.length) return;
    // Une seule ligne par (kind, id) : les index de l'API peuvent citer deux fois la même réputation
    const uniq = [...new Map(rows.splice(0).map((r) => [`${r.kind}:${r.id}`, r])).values()];
    const { error } = await sb.from("wf_names").upsert(uniq, { onConflict: "kind,id" });
    if (error) throw new Error(error.message);
  };
  let done = 0;

  // 1) Index complets : zones (aires de quêtes) et réputations
  const { count } = await sb.from("wf_names").select("*", { count: "exact", head: true }).eq("kind", "zone");
  if (!count || u.searchParams.get("force")) {
    const areas = await api("/data/wow/quest/area/index", tok);
    for (const a of areas?.areas ?? []) rows.push({ kind: "zone", id: a.id, name_fr: a.name, fetched_at: now });
    const facs = await api("/data/wow/reputation-faction/index", tok);
    for (const f of [...(facs?.factions ?? []), ...(facs?.root_factions ?? [])]) rows.push({ kind: "faction", id: f.id, name_fr: f.name, fetched_at: now });
    done += rows.length;
    await flush();
  }

  // 2) PNJ et quêtes cités dans les sources, pas encore traduits
  for (const kind of ["npc", "quest", "zone"]) {
    while (left() > 15_000) {
      const { data: ids, error } = await sb.rpc("wf_missing_names", { p_kind: kind, p_limit: CONCURRENCY * 10 });
      if (error) throw new Error(error.message);
      if (!ids?.length) break;
      for (let i = 0; i < ids.length && left() > 10_000; i += CONCURRENCY) {
        await Promise.all(ids.slice(i, i + CONCURRENCY).map(async ({ id }: { id: number }) => {
          try {
            if (kind === "npc") {
              const c = await api(`/data/wow/creature/${id}`, tok);
              rows.push({ kind, id, name_fr: c?.name ?? null, fetched_at: now });
            } else if (kind === "quest") {
              const q = await api(`/data/wow/quest/${id}`, tok);
              rows.push({ kind, id, name_fr: q?.title ?? null, fetched_at: now, extra: q ? {
                lvl: q.requirements?.min_character_level ?? null, ql: q.level ?? null,
                area: q.area?.name ?? null, faction: q.requirements?.faction?.name ?? null,
              } : null });
            } else {
              const a = await api(`/data/wow/quest/area/${id}`, tok);
              rows.push({ kind, id, name_fr: a?.area ?? a?.name ?? null, fetched_at: now });
            }
          } catch (_e) {
            rows.push({ kind, id, name_fr: null, fetched_at: now });
          }
        }));
        done += rows.length;
        await flush();
      }
    }
  }
  // 3) Objets sans nom français dans l'API de Forever : nom officiel de WoW Classic (mêmes identifiants), à défaut le jeu actuel
  while (left() > 15_000) {
    const { data: ids, error } = await sb.rpc("wf_missing_item_names", { p_limit: CONCURRENCY * 10 });
    if (error) throw new Error(error.message);
    if (!ids?.length) break;
    for (let i = 0; i < ids.length && left() > 10_000; i += CONCURRENCY) {
      await Promise.all(ids.slice(i, i + CONCURRENCY).map(async ({ id }: { id: number }) => {
        let name: string | null = null, src: string | null = null;
        for (const ns of ["static-classic1x-eu", "static-classic-eu", "static-eu"]) {
          try { const it = await api(`/data/wow/item/${id}`, tok, ns); if (it?.name) { name = it.name; src = ns; break; } } catch (_e) { /* namespace suivant */ }
        }
        rows.push({ kind: "item", id, name_fr: name, fetched_at: now, extra: src ? { ns: src } : null });
      }));
      done += rows.length;
      await flush();
    }
  }
  await flush();
  const { data: rest } = await sb.rpc("wf_missing_names_count");
  // Pas fini : on se relance (même méthode que la synchro des sources)
  if (rest && rest > 0 && done > 0) {
    // @ts-ignore EdgeRuntime existe sur Supabase
    EdgeRuntime.waitUntil(fetch(`${Deno.env.get("SUPABASE_URL")}/functions/v1/wowforever-sync-names`, {
      method: "POST", headers: { Authorization: req.headers.get("authorization") ?? "", apikey: req.headers.get("apikey") ?? "" },
    }).catch(() => {}));
  }
  return Response.json({ ok: true, traduits: done, restants: rest ?? null });
});
