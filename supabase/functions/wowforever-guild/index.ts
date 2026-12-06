// WOWFOREVER — hub de guilde partagé.
// Une guilde a deux codes : membre (lire, publier sur le mur, s'inscrire aux commandes) et officier (publier l'export,
// annonces, plans de raid, modération). Les tables ne sont lisibles que par cette fonction (clé de service).
import { createClient } from "npm:@supabase/supabase-js@2";

const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (o: unknown, status = 200) =>
  new Response(JSON.stringify(o), { status, headers: { ...CORS, "Content-Type": "application/json" } });
const fail = (msg: string, status = 400) => json({ error: msg }, status);

async function hash(guildId: string, code: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`wfo:${guildId}:${code.trim()}`));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
const str = (v: unknown, max: number) => (typeof v === "string" ? v.trim().slice(0, max) : "");
const slugOf = () => {
  const a = "abcdefghjkmnpqrstuvwxyz23456789";
  const r = crypto.getRandomValues(new Uint8Array(8));
  return [...r].map((x) => a[x % a.length]).join("");
};
const KINDS = new Set(["news", "lfg", "craft", "plan", "comment", "loot"]);
const OFFICER_KINDS = new Set(["news", "plan", "loot"]);
const STATUSES = new Set(["open", "taken", "done", "closed"]);

// Rôle donné par le code : officier, membre ou rien (petite pause en cas d'échec contre les essais en série)
async function auth(slug: string, code: string) {
  const { data: g } = await sb.from("wf_guilds").select("*").eq("slug", slug).maybeSingle();
  if (!g || !code) { await new Promise((r) => setTimeout(r, 400)); return null; }
  const h = await hash(g.id, code);
  const role = h === g.officer_hash ? "officer" : h === g.member_hash ? "member" : null;
  if (!role) { await new Promise((r) => setTimeout(r, 400)); return null; }
  return { g, role };
}

// Fusion de deux exports de guilde : chaque personnage garde sa fiche la plus récente (champ 19 = date de la fiche),
// chaque sortie sa version la plus récente ; un personnage sans nouvelles depuis 30 jours disparaît.
function mergeRaw(oldRaw: string | null, newRaw: string): string {
  if (!oldRaw) return newRaw;
  const parse = (raw: string) => {
    const lines = raw.split(/\r?\n/).filter(Boolean);
    const members = new Map<string, { line: string; t: number }>(), events = new Map<string, string>();
    for (const l of lines.slice(1)) {
      const f = l.split(";");
      if (f[0] === "E") events.set(f[6] || `${f[1]}-${f[2]}`, l);
      else if (f.length >= 12) members.set(f[0], { line: l, t: Number(f[18]) || 0 });
    }
    return { head: lines[0] || "", at: Number((lines[0] || "").split("|")[3]) || 0, members, events };
  };
  const a = parse(oldRaw), b = parse(newRaw);
  const old = Date.now() / 1000 - 30 * 86400;
  const members = new Map(a.members);
  for (const [k, v] of b.members) { const o = members.get(k); if (!o || v.t >= o.t) members.set(k, v); }
  for (const [k, v] of members) if (!b.members.has(k) && v.t && v.t < old) members.delete(k);
  const events = new Map([...a.events, ...b.events]);
  const head = b.at >= a.at ? b.head : a.head;
  return [head, ...[...members.values()].map((m) => m.line), ...events.values()].join("\n");
}

async function posts(guildId: string) {
  const { data } = await sb.from("wf_guild_posts").select("id,parent_id,kind,author,title,body,data,status,created_at,updated_at")
    .eq("guild_id", guildId).order("created_at", { ascending: false }).limit(400);
  return data ?? [];
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return fail("POST seulement", 405);
  let b: any;
  try { b = await req.json(); } catch { return fail("JSON invalide"); }
  const action = str(b.action, 20);

  if (action === "create") {
    const name = str(b.name, 60), realm = str(b.realm, 60);
    const mc = str(b.memberCode, 64), oc = str(b.officerCode, 64);
    if (!name) return fail("Nom de guilde manquant");
    if (mc.length < 6 || oc.length < 6) return fail("Les codes doivent faire au moins 6 caractères");
    if (mc === oc) return fail("Le code officier doit être différent du code membre");
    for (let i = 0; i < 5; i++) {
      const slug = slugOf();
      const { data: g, error } = await sb.from("wf_guilds").insert({ slug, name, realm, member_hash: "x", officer_hash: "x" }).select().single();
      if (error) continue;
      await sb.from("wf_guilds").update({ member_hash: await hash(g.id, mc), officer_hash: await hash(g.id, oc) }).eq("id", g.id);
      return json({ slug, role: "officer", guild: { name, realm, slug } });
    }
    return fail("Création impossible, réessaie", 500);
  }

  const a = await auth(str(b.slug, 20), str(b.code, 64));
  if (!a) return fail("Guilde ou code incorrect", 403);
  const { g, role } = a;
  const officer = role === "officer";

  if (action === "get") {
    const { data: snaps } = await sb.from("wf_guild_snapshots").select("day,summary,created_at")
      .eq("guild_id", g.id).order("day", { ascending: false }).limit(30);
    const { data: last } = await sb.from("wf_guild_snapshots").select("raw,created_at")
      .eq("guild_id", g.id).order("day", { ascending: false }).limit(1).maybeSingle();
    const { data: chars } = await sb.from("wf_guild_chars").select("name,export,account,updated_at").eq("guild_id", g.id).limit(500);
    const { data: bank } = await sb.from("wf_guild_bank").select("source,seen_at,money,items,names").eq("guild_id", g.id).limit(20);
    const { data: bankLog } = await sb.from("wf_guild_bank_log").select("t,who,kind,item_id,item_name,item_q,qty,money,tab,via")
      .eq("guild_id", g.id).order("t", { ascending: false }).limit(1500);
    return json({ role, guild: { name: g.name, realm: g.realm, slug: g.slug, published_at: g.published_at, synced_at: g.synced_at }, chars: chars ?? [],
      raw: last?.raw ?? null, history: (snaps ?? []).reverse(), posts: await posts(g.id), bank: bank ?? [], bankLog: bankLog ?? [] });
  }

  if (action === "bank") {
    // Banque de guilde (addon) : WFOB1|guilde|heure ; C;source;heure;or;id:n,… ; L;heure;qui;type;objet;qté;or;onglet;via
    const raw = typeof b.raw === "string" ? b.raw.replace(/\^\^/g, "\n") : "";
    if (!/^WFOB1\|/.test(raw) || raw.length > 600_000) return fail("Export de banque invalide");
    const KIND = new Set(["deposit", "withdraw", "move", "repair", "withdrawForTab", "buyTab", "depositSummary"]);
    const clip = (v: string, n: number) => (v ?? "").replace(/[<>]/g, "").trim().slice(0, n);
    const int = (v: string, max: number) => { const n = Number(v); return v !== "" && Number.isInteger(n) && n >= 0 && n <= max ? n : null; };
    const contents: any[] = [], logs: any[] = [];
    // Noms des objets (N;id:qualité:nom), lus dans le jeu
    const names: Record<string, [string, number]> = {};
    for (const l of raw.split("\n")) {
      const m = /^N;(\d{1,8}):(\d):(.{1,90})$/.exec(l);
      if (m && !/[<>|]/.test(m[3])) names[m[1]] = [m[3].trim(), Number(m[2])];
    }
    for (const l of raw.split("\n").slice(1)) {
      const f = l.split(";");
      if (f[0] === "C" && f.length >= 5) {
        const items: Record<string, number> = {};
        for (const p of (f[4] || "").split(",")) {
          const [id, n] = p.split(":").map(Number);
          if (Number.isInteger(id) && id > 0 && id < 10_000_000 && Number.isInteger(n) && n > 0 && n < 1_000_000) items[id] = n;
        }
        const t = int(f[2], 4_000_000_000);
        const nm: Record<string, [string, number]> = {};
        for (const id of Object.keys(items)) if (names[id]) nm[id] = names[id];
        contents.push({ guild_id: g.id, source: clip(f[1], 40) || "Banque", seen_at: new Date((t || Date.now() / 1000) * 1000).toISOString(),
          money: int(f[3], 1e12) ?? 0, items, names: nm, updated_at: new Date().toISOString() });
      } else if (f[0] === "L" && f.length >= 9) {
        const t = int(f[1], 4_000_000_000), kind = clip(f[3], 20);
        if (!t || !KIND.has(kind)) continue;
        const item_id = int(f[4], 10_000_000);
        const nm = item_id ? names[String(item_id)] : undefined;
        logs.push({ t, who: clip(f[2], 60) || "?", kind, item_id, qty: int(f[5], 1_000_000),
          money: int(f[6], 1e12), tab: int(f[7], 20), via: clip(f[8], 20) || null, item_name: nm?.[0] ?? null, item_q: nm?.[1] ?? null });
      }
    }
    if (contents.length) {
      const { error } = await sb.from("wf_guild_bank").upsert(contents.slice(0, 20), { onConflict: "guild_id,source" });
      if (error) return fail(error.message, 500);
    }
    // Plusieurs membres envoient le même journal du jeu, à une heure près : une opération déjà connue (mêmes
    // champs, à une heure près) n'est pas ajoutée deux fois ; deux opérations identiques restent deux lignes.
    let added = 0;
    if (logs.length) {
      const ts = logs.map((x) => x.t);
      const from = new Date((Math.min(...ts) - 7200) * 1000).toISOString(), to = new Date((Math.max(...ts) + 7200) * 1000).toISOString();
      const { data: have } = await sb.from("wf_guild_bank_log").select("t,who,kind,item_id,qty,money,tab,via")
        .eq("guild_id", g.id).gte("t", from).lte("t", to).limit(20000);
      const key = (x: any) => [x.who, x.kind, x.item_id ?? "", x.qty ?? "", x.money ?? "", x.tab ?? "", x.via ?? ""].join(";");
      // (les noms ne font pas partie de l'identité d'une opération)
      const pool = new Map<string, number[]>();
      for (const h of have ?? []) { const k = key(h); (pool.get(k) ?? pool.set(k, []).get(k)!).push(Date.parse(h.t) / 1000); }
      const rows: any[] = [];
      for (const x of logs) {
        const list = pool.get(key(x)) ?? [];
        const i = list.findIndex((t) => Math.abs(t - x.t) <= 3600);
        if (i >= 0) { list.splice(i, 1); continue; }
        rows.push({ guild_id: g.id, ...x, t: new Date(x.t * 1000).toISOString() });
      }
      for (let i = 0; i < rows.length; i += 500) {
        const { error } = await sb.from("wf_guild_bank_log").insert(rows.slice(i, i + 500));
        if (error) return fail(error.message, 500);
      }
      added = rows.length;
    }
    return json({ ok: true, sources: contents.length, added });
  }

  if (action === "publish") {
    // Officier (collé à la main) ou synchroniseur d'un membre : fusionné avec la copie du jour (fiches les plus récentes)
    let raw = typeof b.raw === "string" ? b.raw.replace(/\^\^/g, "\n") : "";
    if (!/^WFOG[12]\|/.test(raw) || raw.length > 1_500_000) return fail("Export de guilde invalide");
    const { data: prev } = await sb.from("wf_guild_snapshots").select("raw").eq("guild_id", g.id).order("day", { ascending: false }).limit(1).maybeSingle();
    if (/^WFOG2\|/.test(raw) && prev?.raw && /^WFOG2\|/.test(prev.raw)) raw = mergeRaw(prev.raw, raw);
    // Résumé pour l'historique : nom -> [niveau, iLvl, % de l'optimal, accès obtenus]
    const summary: Record<string, number[]> = {};
    for (const l of raw.split("\n").slice(1)) {
      const f = l.split(";");
      if (f[0] !== "E" && f.length >= 12) summary[f[0]] = [Number(f[3]) || 0, Math.round((Number(f[6]) || 0) * 10) / 10, Math.round(Number(f[7]) || 0), (f[9] || "").split("").filter((c) => c === "1").length];
    }
    const day = new Date().toISOString().slice(0, 10);
    const { error } = await sb.from("wf_guild_snapshots").upsert({ guild_id: g.id, day, raw, summary, created_at: new Date().toISOString() }, { onConflict: "guild_id,day" });
    if (error) return fail(error.message, 500);
    await sb.from("wf_guilds").update({ published_at: new Date().toISOString(), updated_at: new Date().toISOString(), ...(b.auto ? { synced_at: new Date().toISOString() } : {}) }).eq("id", g.id);
    return json({ ok: true });
  }

  if (action === "chars") {
    // Exports des personnages d'un compte (synchroniseur) : l'onglet Perso du site se remplit tout seul
    const list = b.chars && typeof b.chars === "object" ? Object.entries(b.chars).slice(0, 60) : [];
    const account = str(b.account, 40) || null;
    const rows = list.filter(([n, e]) => typeof n === "string" && n.length <= 60 && typeof e === "string" && /^WFO2\|/.test(e) && e.length < 30_000)
      .map(([name, e]) => ({ guild_id: g.id, name, export: e as string, account, updated_at: new Date().toISOString() }));
    if (rows.length) {
      const { error } = await sb.from("wf_guild_chars").upsert(rows, { onConflict: "guild_id,name" });
      if (error) return fail(error.message, 500);
    }
    return json({ ok: true, n: rows.length });
  }

  if (action === "items") {
    // Noms français et niveaux requis lus dans le jeu par l'addon (client français), envoyés par le synchroniseur
    if (str(b.locale, 8) !== "frFR") return json({ ok: true, n: 0 });
    const list = b.items && typeof b.items === "object" ? Object.entries(b.items).slice(0, 9000) : [];
    const rows: { id: number; name_fr: string; req_level: number | null; appearance_id: number | null; updated_at: string }[] = [];
    for (const [k, v] of list) {
      const id = Number(k);
      if (!Number.isInteger(id) || id <= 0 || id > 10_000_000 || typeof v !== "string") continue;
      const [name, lvl, app] = v.split("~");
      const n = (name ?? "").trim();
      if (!n || n.length > 90 || /[<>|]/.test(n)) continue;
      const l = Number(lvl), ap = Number(app);
      rows.push({ id, name_fr: n, req_level: Number.isInteger(l) && l >= 0 && l <= 70 ? l : null,
        appearance_id: Number.isInteger(ap) && ap > 0 && ap < 10_000_000 ? ap : null, updated_at: new Date().toISOString() });
    }
    for (let i = 0; i < rows.length; i += 500) {
      const { error } = await sb.from("wf_client_items").upsert(rows.slice(i, i + 500), { onConflict: "id" });
      if (error) return fail(error.message, 500);
    }
    // Marchands : « prix en cuivre~valeur:monnaie/…~grade requis »
    const vend = b.vendor && typeof b.vendor === "object" ? Object.entries(b.vendor).slice(0, 3000) : [];
    const vrows: { id: number; vendor_cost: string; rank_req: string | null; updated_at: string }[] = [];
    for (const [k, v] of vend) {
      const id = Number(k);
      if (!Number.isInteger(id) || id <= 0 || id > 10_000_000 || typeof v !== "string" || v.length > 300 || /[<>|]/.test(v)) continue;
      const [price, costs, rank] = v.split("~");
      if (!/^\d+$/.test(price ?? "") || !/^(\d+:[^/]+(\/\d+:[^/]+)*)?$/.test(costs ?? "")) continue;
      vrows.push({ id, vendor_cost: `${price}~${costs ?? ""}`, rank_req: (rank ?? "").trim().slice(0, 80) || null, updated_at: new Date().toISOString() });
    }
    for (let i = 0; i < vrows.length; i += 500) {
      const { error } = await sb.from("wf_client_items").upsert(vrows.slice(i, i + 500), { onConflict: "id" });
      if (error) return fail(error.message, 500);
    }
    return json({ ok: true, n: rows.length, vendor: vrows.length });
  }

  if (action === "post") {
    const kind = str(b.kind, 10);
    if (!KINDS.has(kind)) return fail("Type inconnu");
    if (OFFICER_KINDS.has(kind) && !officer) return fail("Réservé aux officiers", 403);
    const author = str(b.author, 40);
    if (!author) return fail("Indique ton personnage");
    const row = { guild_id: g.id, kind, author, title: str(b.title, 120) || null, body: str(b.body, 2000) || null,
      data: b.data && typeof b.data === "object" && JSON.stringify(b.data).length < 20_000 ? b.data : {},
      parent_id: Number.isInteger(b.parent_id) ? b.parent_id : null };
    if (row.parent_id) {
      const { data: p } = await sb.from("wf_guild_posts").select("id").eq("id", row.parent_id).eq("guild_id", g.id).maybeSingle();
      if (!p) return fail("Message introuvable");
    }
    const { count } = await sb.from("wf_guild_posts").select("id", { count: "exact", head: true })
      .eq("guild_id", g.id).gte("created_at", new Date(Date.now() - 3600e3).toISOString());
    if ((count ?? 0) > 300) return fail("Trop de messages cette heure-ci", 429);
    const { error } = await sb.from("wf_guild_posts").insert(row);
    if (error) return fail(error.message, 500);
    return json({ ok: true, posts: await posts(g.id) });
  }

  if (action === "update") {
    const id = Number(b.id);
    const { data: p } = await sb.from("wf_guild_posts").select("*").eq("id", id).eq("guild_id", g.id).maybeSingle();
    if (!p) return fail("Message introuvable");
    const upd: Record<string, unknown> = { updated_at: new Date().toISOString() };
    // Membres : statut (prise en charge, terminé) et données (preneur, inscrits) ; officiers et auteur : tout
    const owner = officer || str(b.author, 40) === p.author;
    if (b.status !== undefined) { if (!STATUSES.has(b.status)) return fail("Statut inconnu"); upd.status = b.status; }
    if (b.data && typeof b.data === "object" && JSON.stringify(b.data).length < 20_000) upd.data = { ...p.data, ...b.data };
    if (owner && b.body !== undefined) upd.body = str(b.body, 2000) || null;
    if (owner && b.title !== undefined) upd.title = str(b.title, 120) || null;
    if (p.kind === "plan" && !officer && (upd.body !== undefined || upd.title !== undefined)) return fail("Réservé aux officiers", 403);
    await sb.from("wf_guild_posts").update(upd).eq("id", id);
    return json({ ok: true, posts: await posts(g.id) });
  }

  if (action === "delete") {
    const id = Number(b.id);
    const { data: p } = await sb.from("wf_guild_posts").select("author").eq("id", id).eq("guild_id", g.id).maybeSingle();
    if (!p) return fail("Message introuvable");
    if (!officer && str(b.author, 40) !== p.author) return fail("Seul l'auteur ou un officier peut supprimer", 403);
    await sb.from("wf_guild_posts").delete().eq("id", id).eq("guild_id", g.id);
    return json({ ok: true, posts: await posts(g.id) });
  }

  if (action === "codes") {
    if (!officer) return fail("Réservé aux officiers", 403);
    const upd: Record<string, string> = {};
    const mc = str(b.memberCode, 64), oc = str(b.officerCode, 64);
    if (mc) { if (mc.length < 6) return fail("Code membre trop court"); upd.member_hash = await hash(g.id, mc); }
    if (oc) { if (oc.length < 6) return fail("Code officier trop court"); upd.officer_hash = await hash(g.id, oc); }
    if (mc && oc && mc === oc) return fail("Les deux codes doivent être différents");
    if (Object.keys(upd).length) await sb.from("wf_guilds").update(upd).eq("id", g.id);
    return json({ ok: true });
  }

  return fail("Action inconnue");
});
