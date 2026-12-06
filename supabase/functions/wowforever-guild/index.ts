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
    return json({ role, guild: { name: g.name, realm: g.realm, slug: g.slug, published_at: g.published_at },
      raw: last?.raw ?? null, history: (snaps ?? []).reverse(), posts: await posts(g.id) });
  }

  if (action === "publish") {
    if (!officer) return fail("Réservé aux officiers", 403);
    const raw = typeof b.raw === "string" ? b.raw : "";
    if (!/^WFOG[12]\|/.test(raw) || raw.length > 1_500_000) return fail("Export de guilde invalide");
    const summary = b.summary && typeof b.summary === "object" && JSON.stringify(b.summary).length < 200_000 ? b.summary : {};
    const day = new Date().toISOString().slice(0, 10);
    const { error } = await sb.from("wf_guild_snapshots").upsert({ guild_id: g.id, day, raw, summary, created_at: new Date().toISOString() }, { onConflict: "guild_id,day" });
    if (error) return fail(error.message, 500);
    await sb.from("wf_guilds").update({ published_at: new Date().toISOString(), updated_at: new Date().toISOString() }).eq("id", g.id);
    return json({ ok: true });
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
