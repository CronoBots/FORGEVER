// WOWFOREVER — synchronise la base d'objets officielle de WoW Forever depuis l'API Blizzard.
// Étape 1 : liste tous les objets (recherche par tranches d'ID).
// Étape 2 : récupère le détail (stats, arme, armure…) des objets équipables.
// Lancée régulièrement ; chaque passage fait un petit paquet et sauvegarde sa progression.
import { createClient } from "npm:@supabase/supabase-js@2";

const NS = "static-forever-eu";
const API = "https://eu.api.blizzard.com";
const BUDGET_MS = 45_000;   // court : les fonctions gratuites ont peu de CPU par passage
const CONCURRENCY = 6;
const PAGE = 200;
const MAX_DETAILS = 150;

const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

async function token(): Promise<string> {
  const id = Deno.env.get("BLIZZARD_CLIENT_ID")!;
  const secret = Deno.env.get("BLIZZARD_CLIENT_SECRET")!;
  const r = await fetch("https://oauth.battle.net/token", {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(`${id}:${secret}`), "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
  });
  if (!r.ok) throw new Error(`token ${r.status}`);
  return (await r.json()).access_token;
}

async function api(path: string, tok: string, tries = 3, ns = NS): Promise<any> {
  const url = `${API}${path}${path.includes("?") ? "&" : "?"}namespace=${ns}`;
  for (let i = 0; i < tries; i++) {
    const r = await fetch(url, { headers: { Authorization: `Bearer ${tok}` } });
    if (r.status === 429 || r.status >= 500) { await new Promise((s) => setTimeout(s, 800 * (i + 1))); continue; }
    if (r.status === 404) return null;
    if (!r.ok) throw new Error(`${r.status} ${path}`);
    return await r.json();
  }
  throw new Error(`retries ${path}`);
}

// Image officielle de l'objet (API média), version Forever puis jeu actuel
async function iconUrl(id: number, tok: string): Promise<string | null> {
  for (const ns of [NS, "static-eu"]) {
    const m = await api(`/data/wow/media/item/${id}`, tok, 2, ns).catch(() => null);
    const v = m?.assets?.find((a: any) => a.key === "icon")?.value;
    if (typeof v === "string" && v.startsWith("https://")) return v;
  }
  return null;
}

const loc = (o: any, l: string) => (o && typeof o === "object" ? o[l] : o) ?? null;

Deno.serve(async (req) => {
  const t0 = Date.now();
  const left = () => BUDGET_MS - (Date.now() - t0);
  const tok = await token();
  const { data: state } = await sb.from("wf_sync").select("*").eq("id", "items").single();
  let cursor: number = state?.cursor_id ?? 0;
  let listDone: boolean = state?.list_done ?? false;
  let listed = 0, detailed = 0, errors = 0;

  // Étape 1 : liste
  const save = (msg: string) => sb.from("wf_sync").update({ cursor_id: cursor, list_done: listDone, api_namespace: NS, last_run_at: new Date().toISOString(), last_message: msg }).eq("id", "items");
  let pages = 0;
  while (!listDone && left() > 25_000 && pages < 5) {
    pages++;
    const j = await api(`/data/wow/search/item?id=[${cursor + 1},9999999]&orderby=id&_pageSize=${PAGE}`, tok);
    const res: any[] = j?.results ?? [];
    if (res.length === 0) { listDone = true; break; }
    const rows = res.map((x) => {
      const d = x.data;
      return {
        id: d.id,
        name_fr: loc(d.name, "fr_FR"),
        name_en: loc(d.name, "en_GB") ?? loc(d.name, "en_US"),
        quality: d.quality?.type ?? null,
        item_level: d.level ?? null,
        required_level: d.required_level ?? null,
        item_class: d.item_class?.id ?? null,
        item_subclass: d.item_subclass?.id ?? null,
        subclass_name: loc(d.item_subclass?.name, "fr_FR"),
        inventory_type: d.inventory_type?.type ?? null,
        is_equippable: !!d.is_equippable,
        updated_at: new Date().toISOString(),
      };
    });
    const { error } = await sb.from("wf_items").upsert(rows, { onConflict: "id", ignoreDuplicates: false });
    if (error) throw error;
    listed += rows.length;
    cursor = res[res.length - 1].data.id;
    if (res.length < PAGE) listDone = true;
    await save(`liste en cours (curseur ${cursor})`);
  }

  // Étape 2 : détail des objets équipables
  if (listDone) {
    while (left() > 10_000 && detailed + errors < MAX_DETAILS) {
      // jamais détaillés, ou détaillés il y a plus de 7 jours (correctifs Blizzard)
      const stale = new Date(Date.now() - 7 * 86400_000).toISOString();
      // Objets équipables de l'API et objets des fichiers du jeu (ceux absents de l'API Forever : apparence via le jeu actuel)
      const { data: pending } = await sb.from("wf_items").select("id,icon_url")
        .or(`and(or(is_equippable.eq.true,gd_at.not.is.null),or(detail_at.is.null,detail_at.lt.${stale}))`)
        .order("detail_at", { ascending: true, nullsFirst: true }).limit(CONCURRENCY * 6);
      if (!pending || pending.length === 0) break;
      for (let i = 0; i < pending.length && left() > 10_000; i += CONCURRENCY) {
        const batch = pending.slice(i, i + CONCURRENCY);
        await Promise.all(batch.map(async ({ id, icon_url }) => {
          try {
            const icon = icon_url ?? await iconUrl(id, tok);
            const j = await api(`/data/wow/item/${id}?locale=fr_FR`, tok);
            if (!j) {
              // Absent de l'API Forever : seulement l'apparence (numéro commun à toutes les versions du jeu)
              const r = await api(`/data/wow/item/${id}`, tok, 2, "static-eu").catch(() => null);
              await sb.from("wf_items").update({ appearance_id: r?.appearances?.[0]?.id ?? null, icon_url: icon, detail_at: new Date().toISOString(), detail_error: "404" }).eq("id", id);
              detailed++;
              return;
            }
            const p = j?.preview_item ?? {};
            const stats: Record<string, number> = {};
            for (const s of p.stats ?? []) {
              const k = s.type?.type;
              if (k && typeof s.value === "number") stats[k] = (stats[k] ?? 0) + s.value;
            }
            const w = p.weapon;
            const upd = {
              binding: p.binding?.type ?? null,
              stats,
              armor: p.armor?.value ?? null,
              weapon_dps: w?.dps?.value ?? null,
              weapon_speed: w?.attack_speed?.value != null ? w.attack_speed.value / 1000 : null,
              weapon_min: w?.damage?.min_value ?? null,
              weapon_max: w?.damage?.max_value ?? null,
              spells: (p.spells ?? []).map((s: any) => s.description).filter(Boolean),
              allowed_classes: (p.requirements?.playable_classes?.links ?? []).map((c: any) => c.id),
              allowed_races: (p.requirements?.playable_races?.links ?? []).map((c: any) => c.id),
              // Conditions officielles (textes français de la fiche) : réputation, métier, niveau, unique…
              conditions: [p.requirements?.reputation?.display_string, p.requirements?.skill?.display_string,
                p.requirements?.ability?.display_string, p.unique_equipped, p.limit_category]
                .filter((x: any) => typeof x === "string" && x.trim()).map((x: string) => x.trim()),
              purchase_price: typeof j?.purchase_price === "number" ? j.purchase_price : null,
              // Niveau requis de la fiche officielle (la liste de recherche donne souvent 0)
              required_level: p.requirements?.level?.value ?? (j?.required_level || null),
              // Apparence (cabine d'essayage 3D)
              appearance_id: j?.appearances?.[0]?.id ?? null,
              icon_url: icon,
              detail_at: new Date().toISOString(),
              detail_error: j ? null : "404",
            };
            await sb.from("wf_items").update(upd).eq("id", id);
            detailed++;
          } catch (e) {
            errors++;
            await sb.from("wf_items").update({ detail_at: new Date().toISOString(), detail_error: String(e).slice(0, 200) }).eq("id", id);
          }
        }));
      }
    }
  }

  const msg = `liste +${listed} (curseur ${cursor}${listDone ? ", terminée" : ""}), détails +${detailed}, erreurs ${errors}`;
  await save(msg);
  // Rattrapage : tant qu'il reste des objets à détailler, on enchaîne un autre passage sans attendre la tâche planifiée
  if (listDone && detailed + errors >= MAX_DETAILS && new URL(req.url).searchParams.get("chain") === "1") {
    // @ts-ignore EdgeRuntime existe sur Supabase
    EdgeRuntime.waitUntil(fetch(`${Deno.env.get("SUPABASE_URL")}/functions/v1/wowforever-sync-items?chain=1`, {
      method: "POST", headers: { Authorization: req.headers.get("authorization") ?? "", apikey: req.headers.get("apikey") ?? "" },
    }).catch(() => {}));
  }
  return Response.json({ ok: true, msg });
});
