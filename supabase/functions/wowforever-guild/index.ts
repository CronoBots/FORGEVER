// WOWFOREVER — hub de guilde partagé.
// Une guilde a deux codes : membre (lire, publier sur le mur, s'inscrire aux commandes) et officier (publier l'export,
// annonces, plans de raid, modération). Les tables ne sont lisibles que par cette fonction (clé de service).
// Connexion automatique du synchroniseur : preuve d'appartenance tirée par l'addon (« code de guilde », diffusé par le
// canal caché de la guilde, que seuls les membres reçoivent ; code des officiers par le canal des officiers). Rien de ce
// qui est public (nom de guilde, noms de personnages) ne suffit pour entrer.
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

async function sha(s: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
const hash = (guildId: string, code: string) => sha(`wfo:${guildId}:${code.trim()}`);
const str = (v: unknown, max: number) => (typeof v === "string" ? v.trim().slice(0, max) : "");
const slugOf = () => {
  const a = "abcdefghjkmnpqrstuvwxyz23456789";
  const r = crypto.getRandomValues(new Uint8Array(8));
  return [...r].map((x) => a[x % a.length]).join("");
};
const KINDS = new Set(["news", "lfg", "craft", "plan", "comment", "loot"]);
const OFFICER_KINDS = new Set(["news", "plan", "loot"]);
const STATUSES = new Set(["open", "taken", "done", "closed"]);
const TOKEN_DAYS = 120; // jeton personnel inutilisé depuis 120 jours : périmé (le synchroniseur se reconnecte seul)
const pause = () => new Promise((r) => setTimeout(r, 400));
const nowIso = () => new Date().toISOString();

// Limites de débit : compteur par clé (adresse IP hachée, jamais gardée en clair), sur une fenêtre glissante
async function rateCount(key: string, seconds: number): Promise<number> {
  const k = (await sha("rate:" + key)).slice(0, 40);
  const { count } = await sb.from("wf_rate").select("key", { count: "exact", head: true }).eq("key", k)
    .gte("at", new Date(Date.now() - seconds * 1000).toISOString());
  return count ?? 0;
}
async function rateHit(key: string) {
  const k = (await sha("rate:" + key)).slice(0, 40);
  await sb.from("wf_rate").insert({ key: k });
  if (Math.random() < 0.02) await sb.from("wf_rate").delete().lt("at", new Date(Date.now() - 2 * 86400e3).toISOString());
}
async function tooMany(key: string, max: number, seconds: number): Promise<boolean> {
  if (await rateCount(key, seconds) >= max) return true;
  await rateHit(key);
  return false;
}

// Lecture complète par tranches de 1 000 lignes (le serveur n'en renvoie jamais plus d'un coup)
async function all(build: (from: number, to: number) => any, max = 20000): Promise<any[]> {
  const out: any[] = [];
  for (let from = 0; from < max; from += 1000) {
    const { data, error } = await build(from, Math.min(from + 999, max - 1));
    if (error) throw new Error(error.message);
    out.push(...(data ?? []));
    if (!data || data.length < 1000) break;
  }
  return out;
}

// Rôle donné par le code : officier, membre ou rien
async function auth(slug: string, code: string) {
  const { data: g } = await sb.from("wf_guilds").select("*").eq("slug", slug).maybeSingle();
  if (!g || !code) { await pause(); return null; }
  const h = await hash(g.id, code);
  let role: string | null = h === g.officer_hash ? "officer" : h === g.member_hash ? "member" : null;
  // Compte du jeton personnel (jamais celui envoyé par le navigateur) : seul lui donne accès à « mes » inventaires
  let account: string | null = null, tokenHash: string | null = null;
  let chars: string[] = [];
  // Jeton personnel donné par la connexion automatique (synchroniseur) : « t. » + 24 caractères
  if (!role && code.startsWith("t.")) {
    const { data: t } = await sb.from("wf_guild_tokens").select("role,account,char_name,chars,created_at,last_used_at")
      .eq("guild_id", g.id).eq("token_hash", h).maybeSingle();
    if (t) {
      const last = Date.parse(t.last_used_at || t.created_at);
      if (last < Date.now() - TOKEN_DAYS * 86400e3) {
        await sb.from("wf_guild_tokens").delete().eq("guild_id", g.id).eq("token_hash", h);
      } else {
        role = t.role === "officer" ? "officer" : "member";
        account = t.account || null;
        tokenHash = h;
        chars = [t.char_name, ...String(t.chars || "").split(",")].map((x: string) => (x || "").trim()).filter(Boolean);
        // Dernière utilisation : notée au plus une fois par heure
        if (!t.last_used_at || Date.parse(t.last_used_at) < Date.now() - 3600e3) {
          await sb.from("wf_guild_tokens").update({ last_used_at: nowIso() }).eq("guild_id", g.id).eq("token_hash", h);
        }
      }
    }
  }
  if (!role) { await pause(); return null; }
  return { g, role, account, tokenHash, chars };
}
const nameKey = (s: string) => s.trim().replace(/\s+/g, " ").toLowerCase();
// Région du jeu (les noms de guilde sont uniques par région sur Forever, sans royaumes)
const regionOf = (v: unknown) => { const r = str(v, 4).toLowerCase(); return /^(eu|us|kr|tw|cn)$/.test(r) ? r : ""; };
// Code de guilde de l'addon : 16 à 32 lettres minuscules et chiffres
const secretOf = (v: unknown) => { const s = str(v, 40); return /^[a-z0-9]{16,32}$/.test(s) ? s : ""; };
const randomCode = (n: number) => {
  const a = "abcdefghjkmnpqrstuvwxyz23456789";
  return [...crypto.getRandomValues(new Uint8Array(n))].map((x) => a[x % a.length]).join("");
};
// Guilde écrite en tête d'un export (« WFOG2|guilde@…|… », « WFOB1|guilde|… »)
const headerGuild = (raw: string) => nameKey(((raw.split(/\r?\n/)[0] || "").split("|")[1] || "").split("@")[0]);
// Personnages de la dernière liste de la guilde reçue (en minuscules)
async function guildNames(guildId: string): Promise<Set<string>> {
  const { data: last } = await sb.from("wf_guild_snapshots").select("raw").eq("guild_id", guildId).order("day", { ascending: false }).limit(1).maybeSingle();
  return new Set(String(last?.raw || "").split("\n").slice(1).map((l: string) => l.split(";"))
    .filter((f: string[]) => f[0] !== "E" && f.length >= 12).map((f: string[]) => f[0].toLowerCase()));
}
const inList = (names: Set<string>, c: string) => names.has(c.toLowerCase()) || names.has(c.toLowerCase().replace(/-.*$/, ""));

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

// Messages du mur : « mine » dit seulement si le message est à toi (le propriétaire n'est jamais renvoyé)
async function posts(guildId: string, owner: string | null) {
  const { data } = await sb.from("wf_guild_posts").select("id,parent_id,kind,author,title,body,data,status,created_at,updated_at,owner")
    .eq("guild_id", guildId).order("created_at", { ascending: false }).limit(400);
  return (data ?? []).map(({ owner: o, ...p }: any) => ({ ...p, mine: !!owner && o === owner }));
}

// Jetons des membres partis : ceux dont aucun personnage n'est dans la liste de la guilde envoyée par un officier.
// Par prudence, rien n'est révoqué si la liste semble incomplète (plus de la moitié des jetons toucherait).
async function revokeAbsent(guildId: string, roster: string, keep: string | null): Promise<number> {
  const names = new Set(roster.split(",").map((x) => x.trim().toLowerCase()).filter(Boolean));
  if (names.size < 1) return 0;
  const { data: toks } = await sb.from("wf_guild_tokens").select("token_hash,char_name,chars").eq("guild_id", guildId).limit(2000);
  const gone = (toks ?? []).filter((t: any) => t.token_hash !== keep && ![t.char_name, ...String(t.chars || "").split(",")]
    .map((x: string) => (x || "").trim()).filter(Boolean).some((c: string) => inList(names, c)));
  if (!gone.length || gone.length > Math.max(2, Math.floor((toks ?? []).length / 2))) return 0;
  for (const t of gone) await sb.from("wf_guild_tokens").delete().eq("guild_id", guildId).eq("token_hash", t.token_hash);
  return gone.length;
}

// Codes de guilde présentés : le plus récent, puis les précédents gardés par l'addon (6 au plus)
const proofList = (v: unknown, first: string) => [first, ...(Array.isArray(v) ? v.slice(0, 6).map(secretOf) : [])].filter(Boolean);
async function matchAny(guildId: string, prefix: string, list: string[], h: string | null): Promise<boolean> {
  if (!h) return false;
  for (const x of list) if (await hash(guildId, prefix + x) === h) return true;
  return false;
}
const validT = (t: number) => Number.isInteger(t) && t > 0 && t <= Date.now() / 1000 + 600;

// Nouveau code de guilde (plus récent que celui connu) : enregistré, espace relié au nom de la guilde en jeu, accès des
// membres partis révoqués (liste de la guilde envoyée par l'officier)
async function registerKey(g: any, guild: string, region: string, t: number, m: string, o: string, roster: string, keep: string | null) {
  if (g.secret_t && t <= Number(g.secret_t)) return { unchanged: true, linked: !!g.secret_hash, revoked: 0 };
  const key = region ? `${nameKey(guild)}@${region}` : nameKey(guild);
  const upd: Record<string, unknown> = { secret_hash: await hash(g.id, "s:" + m), officer_secret_hash: await hash(g.id, "o:" + o), secret_t: t, updated_at: nowIso() };
  const { data: other } = await sb.from("wf_guilds").select("id").eq("name_key", key).neq("id", g.id).maybeSingle();
  if (!other) upd.name_key = key;
  const { error } = await sb.from("wf_guilds").update(upd).eq("id", g.id);
  if (error) throw new Error(error.message);
  Object.assign(g, upd);
  return { unchanged: false, linked: !other, revoked: await revokeAbsent(g.id, roster, keep) };
}

// Erreur imprévue (base indisponible…) : réponse propre, lisible par le site et le synchroniseur
Deno.serve(async (req) => {
  try { return await handle(req); } catch (e) { return fail("Erreur du serveur, réessaie : " + String((e as Error)?.message || e).slice(0, 200), 500); }
});

async function handle(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return fail("POST seulement", 405);
  let b: any;
  try { b = await req.json(); } catch { return fail("JSON invalide"); }
  const action = str(b.action, 20);
  const ip = (req.headers.get("x-forwarded-for") || req.headers.get("cf-connecting-ip") || "?").split(",")[0].trim();

  if (action === "create") {
    if (await tooMany("create:" + ip, 5, 3600)) return fail("Trop de créations depuis cette connexion : réessaie dans une heure", 429);
    const name = str(b.name, 60), realm = str(b.realm, 60);
    const mc = str(b.memberCode, 64), oc = str(b.officerCode, 64);
    if (!name) return fail("Nom de guilde manquant");
    if (mc.length < 6 || oc.length < 6) return fail("Les codes doivent faire au moins 6 caractères");
    if (mc === oc) return fail("Le code officier doit être différent du code membre");
    for (let i = 0; i < 5; i++) {
      const slug = slugOf();
      // Espace créé sur le site : pas encore relié à la guilde en jeu (name_key vide). Le lien se fait quand le
      // synchroniseur d'un officier envoie le code de guilde de l'addon : un nom de guilde tapé ne suffit pas.
      const { data: g, error } = await sb.from("wf_guilds").insert({ slug, name, realm, name_key: null, member_hash: "x", officer_hash: "x" }).select().single();
      if (error) continue;
      await sb.from("wf_guilds").update({ member_hash: await hash(g.id, mc), officer_hash: await hash(g.id, oc) }).eq("id", g.id);
      return json({ slug, role: "officer", guild: { name, realm, slug } });
    }
    return fail("Création impossible, réessaie", 500);
  }

  if (action === "auto") {
    // Connexion automatique du synchroniseur. Preuve : le code de guilde de l'addon (membre) ou celui des officiers.
    // Espace créé s'il n'existe pas, seulement par un officier (il a les deux codes).
    if (await tooMany("auto:" + ip, 30, 3600)) return fail("Trop de connexions depuis cette connexion : réessaie dans une heure", 429);
    const guild = str(b.guild, 60), account = str(b.account, 40), region = regionOf(b.region);
    const proof = secretOf(b.proof), oproof = secretOf(b.officerProof), t = Number(b.secretT);
    // Code complet (membres + officiers) : seul un officier l'a
    const keyOk = !!proof && !!oproof && validT(t);
    const proofs = proofList(b.oldProofs, proof), oproofs = proofList(b.oldOfficerProofs, oproof);
    const roster = str(b.roster, 60000);
    // Personnages du compte (« Nom Prénom,Autre »)
    const charList = str(b.char, 700).split(",").map((x) => x.trim()).filter(Boolean).slice(0, 10);
    let char = charList[0] || "";
    if (!guild || !char) return fail("Guilde ou personnage manquant");
    if (account && await tooMany("auto-acct:" + account, 12, 3600)) return fail("Trop de connexions pour ce synchroniseur : réessaie dans une heure", 429);
    const legacyKey = nameKey(guild), key = region ? `${legacyKey}@${region}` : legacyKey;
    let { data: g } = await sb.from("wf_guilds").select("*").eq("name_key", key).maybeSingle();
    // Espace d'avant le code de guilde (nom sans région)
    if (!g && key !== legacyKey) ({ data: g } = await sb.from("wf_guilds").select("*").eq("name_key", legacyKey).eq("legacy", true).maybeSingle());
    let role = "member";
    if (!g) {
      if (!keyOk) return fail("L'espace de cette guilde n'existe pas encore : il est créé dès qu'un officier qui a l'addon et la synchronisation se connecte.", 403);
      for (let i = 0; i < 5 && !g; i++) {
        const { data, error } = await sb.from("wf_guilds").insert({ slug: slugOf(), name: guild, realm: region.toUpperCase(), name_key: key, member_hash: "x", officer_hash: "x" }).select().single();
        if (!error) g = data;
        else if (/name_key/.test(error.message)) return fail("Connexion impossible, réessaie dans 5 minutes", 409);
      }
      if (!g) return fail("Création impossible, réessaie", 500);
      // Codes d'accès aléatoires (jamais montrés) : l'accès passe par les jetons personnels
      await sb.from("wf_guilds").update({ member_hash: await hash(g.id, randomCode(16)), officer_hash: await hash(g.id, randomCode(20)),
        secret_hash: await hash(g.id, "s:" + proof), officer_secret_hash: await hash(g.id, "o:" + oproof),
        secret_t: t }).eq("id", g.id);
      role = "officer";
    } else if (g.secret_hash) {
      // Code actuel, ou un code précédent encore connu du serveur (l'officier qui l'a renouvelé n'a pas encore synchronisé)
      const isOff = await matchAny(g.id, "o:", oproofs, g.officer_secret_hash);
      if (isOff) role = "officer";
      else if (await matchAny(g.id, "s:", proofs, g.secret_hash)) role = "member";
      else {
        await rateHit("fail:" + ip);
        return fail("Code de guilde de l'addon absent ou périmé : connecte-toi en jeu (l'addon le reçoit de la guilde), puis réessaie.", 403);
      }
      // Officier avec un code plus récent (un membre est parti depuis) : enregistré
      if (isOff && keyOk) await registerKey(g, guild, region, t, proof, oproof, roster, null);
    } else {
      // Espace d'avant le code de guilde : relié au jeu quand un synchroniseur déjà connecté envoie le premier code
      // (action « secret »). D'ici là, pas de nouvelle connexion : un nom de personnage ne prouve rien.
      await rateHit("fail:" + ip);
      return fail("Cet espace n'est pas encore relié au code de guilde de l'addon : il le sera dès qu'un membre déjà connecté synchronise avec la dernière version.", 403);
    }
    // Un seul jeton par synchroniseur : l'ancien est remplacé
    if (account) await sb.from("wf_guild_tokens").delete().eq("guild_id", g.id).eq("account", account);
    const token = "t." + randomCode(24);
    const { error } = await sb.from("wf_guild_tokens").insert({ guild_id: g.id, token_hash: await hash(g.id, token), account: account || null,
      char_name: char, chars: charList.join(",").slice(0, 700), role });
    if (error) return fail(error.message, 500);
    return json({ slug: g.slug, code: token, role, guild: { name: g.name, slug: g.slug } });
  }

  // Trop d'essais de codes faux depuis cette connexion : pause de 10 minutes
  if (await rateCount("fail:" + ip, 600) >= 40) return fail("Trop d'essais : réessaie dans 10 minutes", 429);
  const a = await auth(str(b.slug, 20), str(b.code, 64));
  // 401 : accès coupé ou périmé (le synchroniseur se reconnecte seul avec le code de guilde de l'addon)
  if (!a) { await rateHit("fail:" + ip); return fail("Guilde ou code incorrect", 401); }
  const { g, role } = a;
  // Ton compte : celui du jeton personnel, sinon l'identifiant aléatoire de ton synchroniseur (16 caractères, jamais
  // renvoyé aux autres membres) envoyé par l'addon ou par ton lien personnel. Il sert de clé pour tes propres données.
  const claimed = str(b.account, 40);
  const myAccount: string | null = a.account || (/^[0-9a-f]{12,40}$/i.test(claimed) ? claimed : null);
  const officer = role === "officer";
  // Propriétaire de tes messages : ton compte, sinon la clé aléatoire de ton navigateur (jamais renvoyée)
  const device = str(b.device, 64);
  const owner: string | null = myAccount ? "a:" + myAccount
    : /^[0-9a-f]{24,64}$/i.test(device) ? "d:" + (await sha("device:" + device.toLowerCase())).slice(0, 40) : null;

  if (action === "whoami") return json({ role, guild: { name: g.name, slug: g.slug }, linked: !!g.secret_hash });

  if (action === "get") {
    const { data: snaps } = await sb.from("wf_guild_snapshots").select("day,summary,created_at")
      .eq("guild_id", g.id).order("day", { ascending: false }).limit(30);
    const { data: last } = await sb.from("wf_guild_snapshots").select("raw,created_at")
      .eq("guild_id", g.id).order("day", { ascending: false }).limit(1).maybeSingle();
    const { data: charRows } = await sb.from("wf_guild_chars").select("name,export,account,updated_at").eq("guild_id", g.id).limit(500);
    // Le compte des autres n'est jamais renvoyé ; « mine » dit seulement si le personnage est à toi. Les objets de tes sacs
    // (8e champ de l'export) ne sont envoyés qu'à toi.
    const chars = (charRows ?? []).map((c: any) => {
      const mine = !!myAccount && c.account === myAccount;
      let exp = String(c.export || "");
      if (!mine) { const f = exp.split("|"); if (f.length > 7) { f[7] = ""; exp = f.join("|"); } }
      return { name: c.name, export: exp, updated_at: c.updated_at, mine };
    });
    const { data: bank } = await sb.from("wf_guild_bank").select("source,seen_at,money,items,names").eq("guild_id", g.id).limit(20);
    const bankLog = await all((f, t) => sb.from("wf_guild_bank_log").select("t,who,kind,item_id,item_name,item_q,qty,money,tab,via")
      .eq("guild_id", g.id).order("t", { ascending: false }).order("id", { ascending: false }).range(f, t), 1500);
    // Tous les prix de l'hôtel des ventes (par tranches de 1 000)
    const ah = await all((f, t) => sb.from("wf_ah_prices").select("faction,item_id,price,qty,seen_at,hist").eq("guild_id", g.id)
      .order("faction").order("item_id").range(f, t), 20000);
    const { data: rares } = await sb.from("wf_rares").select("key,kind,name,cls,zone,x,y,seen_at,who,n").eq("guild_id", g.id)
      .order("seen_at", { ascending: false }).limit(500);
    return json({ role, guild: { name: g.name, realm: g.realm, slug: g.slug, published_at: g.published_at, synced_at: g.synced_at, linked: !!g.secret_hash },
      chars: chars ?? [], raw: last?.raw ?? null, history: (snaps ?? []).reverse(), posts: await posts(g.id, owner), bank: bank ?? [], bankLog,
      ah, rares: rares ?? [] });
  }

  if (action === "inv_get") {
    // Inventaires (sacs, banque, porté, or) : seulement ceux du compte du jeton personnel, jamais celui d'un autre
    if (!myAccount) return json({ inv: [], error: "Ouvre le site avec ton lien personnel (synchronisation) pour voir tes sacs." });
    const { data } = await sb.from("wf_inventory").select("name,data,updated_at").eq("guild_id", g.id).eq("account", myAccount).limit(60);
    return json({ inv: data ?? [] });
  }

  if (action === "ah") {
    // Prix de l'hôtel des ventes (addon) : WFOA1|faction|heure ^^ P;id;prix;quantité;jour:prix,…
    const raw = typeof b.raw === "string" ? b.raw.replace(/\^\^/g, "\n") : "";
    if (!/^WFOA1\|/.test(raw) || raw.length > 900_000) return fail("Export HV invalide");
    const lines = raw.split("\n");
    const [, faction, at] = lines[0].split("|");
    const fac = /^(Horde|Alliance)$/.test(faction) ? faction : null;
    const t = Number(at);
    if (!fac || !Number.isInteger(t) || t <= 0) return fail("En-tête HV invalide");
    const seen = new Date(t * 1000).toISOString();
    const rows: any[] = [];
    for (const l of lines.slice(1)) {
      const f = l.split(";");
      if (f[0] !== "P" || f.length < 4) continue;
      const id = Number(f[1]), price = Number(f[2]), qty = Number(f[3]);
      if (!Number.isInteger(id) || id <= 0 || id > 10_000_000 || !Number.isFinite(price) || price <= 0 || price > 1e12) continue;
      const hist: Record<string, number> = {};
      for (const p of (f[4] || "").split(",")) { const [d, v] = p.split(":").map(Number); if (Number.isInteger(d) && d > 15000 && d < 40000 && v > 0) hist[d] = v; }
      rows.push({ guild_id: g.id, faction: fac, item_id: id, price: Math.floor(price), qty: Number.isInteger(qty) && qty >= 0 ? Math.min(qty, 1e6) : 0, seen_at: seen, hist });
    }
    // Un scan plus ancien que celui déjà connu ne remplace pas le prix, mais complète l'historique
    const ids = rows.map((r) => r.item_id);
    const have = new Map<number, any>();
    for (let i = 0; i < ids.length; i += 1000) {
      const { data } = await sb.from("wf_ah_prices").select("item_id,price,qty,seen_at,hist").eq("guild_id", g.id).eq("faction", fac).in("item_id", ids.slice(i, i + 1000));
      for (const h of data ?? []) have.set(h.item_id, h);
    }
    const day = Math.floor(Date.now() / 86400000);
    const out = rows.map((r) => {
      const h = have.get(r.item_id);
      const hist: Record<string, number> = { ...(h?.hist ?? {}) };
      for (const [d, v] of Object.entries(r.hist)) hist[d] = hist[d] ? Math.min(hist[d], v as number) : (v as number);
      for (const d of Object.keys(hist)) if (day - Number(d) >= 30) delete hist[d];
      const newer = !h || Date.parse(h.seen_at) <= Date.parse(r.seen_at);
      return { ...r, price: newer ? r.price : h.price, qty: newer ? r.qty : h.qty, seen_at: newer ? r.seen_at : h.seen_at, hist, updated_at: nowIso() };
    });
    for (let i = 0; i < out.length; i += 500) {
      const { error } = await sb.from("wf_ah_prices").upsert(out.slice(i, i + 500), { onConflict: "guild_id,faction,item_id" });
      if (error) return fail(error.message, 500);
    }
    return json({ ok: true, n: out.length });
  }

  if (action === "inv") {
    // Inventaires (addon) : WFOI1 ^^ C;nom;classe;niveau;or;libres;places;libres banque;places banque;heure;heure banque;sacs;banque;porté
    const account = myAccount;
    if (!account) return fail("Compte du synchroniseur manquant", 403);
    const raw = typeof b.raw === "string" ? b.raw.replace(/\^\^/g, "\n") : "";
    if (!/^WFOI1/.test(raw) || raw.length > 900_000) return fail("Export d'inventaire invalide");
    const items = (v: string) => {
      const o: Record<string, number> = {};
      for (const p of (v || "").split(",")) { const [id, n] = p.split(":").map(Number); if (Number.isInteger(id) && id > 0 && id < 10_000_000 && Number.isInteger(n) && n > 0 && n < 1_000_000) o[id] = n; }
      return o;
    };
    const num = (v: string) => { const n = Number(v); return v !== "" && Number.isFinite(n) && n >= 0 ? n : null; };
    const rows: any[] = [];
    // Noms des objets lus dans le jeu : N;id;qualité;nom
    const names: Record<string, [string, number]> = {};
    for (const l of raw.split("\n")) {
      const f = l.split(";");
      if (f[0] === "N" && f.length >= 4) { const id = Number(f[1]); const n = f.slice(3).join(" ").replace(/[<>|]/g, "").trim().slice(0, 90); if (Number.isInteger(id) && id > 0 && n) names[id] = [n, Number(f[2]) || 1]; }
    }
    for (const l of raw.split("\n").filter((x) => x.startsWith("C;")).slice(0, 60)) {
      const f = l.split(";");
      if (f[0] !== "C" || f.length < 14) continue;
      const name = (f[1] || "").replace(/[<>]/g, "").trim().slice(0, 60);
      if (!name) continue;
      rows.push({ guild_id: g.id, account, name, updated_at: nowIso(), data: {
        cls: f[2].slice(0, 20), level: num(f[3]), money: num(f[4]), free: num(f[5]), size: num(f[6]), bankFree: num(f[7]), bankSize: num(f[8]),
        t: num(f[9]), bankT: num(f[10]), bags: items(f[11]), bank: items(f[12]), worn: items(f[13]), names: {} as Record<string, [string, number]> } });
      const d = rows[rows.length - 1].data;
      for (const id of [...Object.keys(d.bags), ...Object.keys(d.bank), ...Object.keys(d.worn)]) if (names[id]) d.names[id] = names[id];
    }
    if (rows.length) {
      const { error } = await sb.from("wf_inventory").upsert(rows, { onConflict: "guild_id,account,name" });
      if (error) return fail(error.message, 500);
    }
    return json({ ok: true, n: rows.length });
  }

  if (action === "rares") {
    // Monstres rares et trésors repérés (addon) : R;clé;nom;classification;zone;x;y;heure;vu par;nombre
    const raw = typeof b.raw === "string" ? b.raw.replace(/\^\^/g, "\n") : "";
    if (!/^WFOR1/.test(raw) || raw.length > 400_000) return fail("Export des rares invalide");
    const clip = (v: string, n: number) => (v ?? "").replace(/[<>]/g, "").trim().slice(0, n);
    const rows: any[] = [];
    for (const l of raw.split("\n").slice(1, 2001)) {
      const f = l.split(";");
      if ((f[0] !== "R" && f[0] !== "T") || f.length < 10) continue;
      const t = Number(f[7]);
      if (!Number.isInteger(t) || t <= 0) continue;
      const x = Number(f[5]), y = Number(f[6]);
      rows.push({ guild_id: g.id, key: (f[0] + ":" + clip(f[1], 100)), kind: f[0] === "R" ? "rare" : "treasure", name: clip(f[2], 80) || "?",
        cls: clip(f[3], 20) || null, zone: clip(f[4], 80) || null, x: f[5] !== "" && x >= 0 && x <= 100 ? x : null, y: f[6] !== "" && y >= 0 && y <= 100 ? y : null,
        seen_at: new Date(t * 1000).toISOString(), who: clip(f[8], 60) || null, n: Math.max(1, Math.min(100000, Number(f[9]) || 1)), updated_at: nowIso() });
    }
    // Le plus récent gagne (plusieurs membres voient le même rare)
    const keys = rows.map((r) => r.key);
    const have = new Map<string, string>();
    for (let i = 0; i < keys.length; i += 500) {
      const { data } = await sb.from("wf_rares").select("key,seen_at").eq("guild_id", g.id).in("key", keys.slice(i, i + 500));
      for (const h of data ?? []) have.set(h.key, h.seen_at);
    }
    const out = rows.filter((r) => !have.has(r.key) || Date.parse(have.get(r.key)!) < Date.parse(r.seen_at));
    if (out.length) {
      const { error } = await sb.from("wf_rares").upsert(out, { onConflict: "guild_id,key" });
      if (error) return fail(error.message, 500);
    }
    return json({ ok: true, n: out.length });
  }

  if (action === "bank") {
    // Banque de guilde (addon) : WFOB1|guilde|heure ; C;source;heure;or;id:n,… ; L;heure;qui;type;objet;qté;or;onglet;via
    const raw = typeof b.raw === "string" ? b.raw.replace(/\^\^/g, "\n") : "";
    if (!/^WFOB1\|/.test(raw) || raw.length > 600_000) return fail("Export de banque invalide");
    // Banque d'une autre guilde (sauvegarde écrite par un personnage d'une autre guilde) : refusée
    // (espace créé sur le site, pas encore relié au jeu : son nom peut différer, un officier peut envoyer)
    if (headerGuild(raw) !== nameKey(g.name) && (g.name_key || !officer)) return fail(`Cette banque vient de la guilde « ${headerGuild(raw)} », pas de cet espace`, 409);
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
          money: int(f[3], 1e12) ?? 0, items, names: nm, updated_at: nowIso() });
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
      // Une copie plus ancienne (vue avant celle déjà reçue d'un autre membre) ne remplace pas la plus récente
      const { data: have } = await sb.from("wf_guild_bank").select("source,seen_at").eq("guild_id", g.id);
      const seen = new Map((have ?? []).map((h: any) => [h.source, Date.parse(h.seen_at)]));
      const fresh = contents.slice(0, 20).filter((c) => !seen.has(c.source) || Date.parse(c.seen_at) >= (seen.get(c.source) as number));
      if (fresh.length) {
        const { error } = await sb.from("wf_guild_bank").upsert(fresh, { onConflict: "guild_id,source" });
        if (error) return fail(error.message, 500);
      }
    }
    // Plusieurs membres envoient le même journal du jeu, à une heure près : une opération déjà connue (mêmes
    // champs, à une heure près) n'est pas ajoutée deux fois ; deux opérations identiques restent deux lignes.
    let added = 0;
    if (logs.length) {
      const ts = logs.map((x) => x.t);
      const from = new Date((Math.min(...ts) - 7200) * 1000).toISOString(), to = new Date((Math.max(...ts) + 7200) * 1000).toISOString();
      // Toutes les opérations de la période (par tranches de 1 000), pour ne rien compter deux fois
      const have = await all((f, t) => sb.from("wf_guild_bank_log").select("t,who,kind,item_id,qty,money,tab,via")
        .eq("guild_id", g.id).gte("t", from).lte("t", to).order("id").range(f, t), 20000);
      const key = (x: any) => [x.who, x.kind, x.item_id ?? "", x.qty ?? "", x.money ?? "", x.tab ?? "", x.via ?? ""].join(";");
      // (les noms ne font pas partie de l'identité d'une opération)
      const pool = new Map<string, number[]>();
      for (const h of have) { const k = key(h); (pool.get(k) ?? pool.set(k, []).get(k)!).push(Date.parse(h.t) / 1000); }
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
    // Officier (collé à la main, WFOG1 ou WFOG2) ou synchroniseur d'un membre (WFOG2, fusionné avec la copie du jour :
    // fiches les plus récentes, aucun personnage retiré). Remplacer toute la liste est réservé aux officiers.
    let raw = typeof b.raw === "string" ? b.raw.replace(/\^\^/g, "\n") : "";
    if (!/^WFOG[12]\|/.test(raw) || raw.length > 1_500_000) return fail("Export de guilde invalide");
    if (/^WFOG1\|/.test(raw) && !officer) return fail("Réservé aux officiers", 403);
    // Liste d'une autre guilde : refusée (au lieu de mélanger deux guildes)
    if (headerGuild(raw) !== nameKey(g.name) && (g.name_key || !officer)) return fail(`Cet export vient de la guilde « ${headerGuild(raw)} », pas de cet espace`, 409);
    const { data: prev } = await sb.from("wf_guild_snapshots").select("raw").eq("guild_id", g.id).order("day", { ascending: false }).limit(1).maybeSingle();
    if (/^WFOG2\|/.test(raw) && prev?.raw && /^WFOG2\|/.test(prev.raw)) raw = mergeRaw(prev.raw, raw);
    else if (!officer && prev?.raw) return fail("Réservé aux officiers", 403);
    // Résumé pour l'historique : nom -> [niveau, iLvl, % de l'optimal, accès obtenus]
    const summary: Record<string, number[]> = {};
    for (const l of raw.split("\n").slice(1)) {
      const f = l.split(";");
      if (f[0] !== "E" && f.length >= 12) summary[f[0]] = [Number(f[3]) || 0, Math.round((Number(f[6]) || 0) * 10) / 10, Math.round(Number(f[7]) || 0), (f[9] || "").split("").filter((c) => c === "1").length];
    }
    const day = new Date().toISOString().slice(0, 10);
    const { error } = await sb.from("wf_guild_snapshots").upsert({ guild_id: g.id, day, raw, summary, created_at: nowIso() }, { onConflict: "guild_id,day" });
    if (error) return fail(error.message, 500);
    await sb.from("wf_guilds").update({ published_at: nowIso(), updated_at: nowIso(), ...(b.auto ? { synced_at: nowIso() } : {}) }).eq("id", g.id);
    return json({ ok: true });
  }

  if (action === "chars") {
    // Exports des personnages d'un compte (synchroniseur) : l'onglet Perso du site se remplit tout seul.
    // Seuls les personnages de cette guilde (dernière liste reçue) sont gardés : un reroll d'une autre guilde reste privé.
    const list = b.chars && typeof b.chars === "object" ? Object.entries(b.chars).slice(0, 60) : [];
    const account = myAccount;
    if (!account) return fail("Compte du synchroniseur manquant", 403);
    const names = await guildNames(g.id);
    // Un personnage publié par un autre compte depuis moins de 14 jours n'est pas écrasé (synchroniseur réinstallé :
    // la fiche se libère au bout de 14 jours sans nouvelles)
    const owned = await all((f, t) => sb.from("wf_guild_chars").select("name,account,updated_at").eq("guild_id", g.id).order("name").range(f, t), 5000);
    const fresh14 = Date.now() - 14 * 86400e3;
    const taken = new Set(owned.filter((o: any) => o.account && o.account !== account && Date.parse(o.updated_at) > fresh14).map((o: any) => o.name));
    const rows = list.filter(([n]) => !taken.has(n as string) && (names.size === 0 || inList(names, String(n))))
      .filter(([n, e]) => typeof n === "string" && n.length <= 60 && typeof e === "string" && /^WFO2\|/.test(e) && e.length < 30_000)
      .map(([name, e]) => ({ guild_id: g.id, name, export: e as string, account, updated_at: nowIso() }));
    if (rows.length) {
      const { error } = await sb.from("wf_guild_chars").upsert(rows, { onConflict: "guild_id,name" });
      if (error) return fail(error.message, 500);
    }
    return json({ ok: true, n: rows.length, skipped: list.length - rows.length });
  }

  if (action === "items") {
    // Noms français, niveaux requis et apparences lus dans le jeu par l'addon (client français), envoyés par le
    // synchroniseur. Données communes à tous les visiteurs : une valeur déjà fournie par une autre guilde n'est jamais
    // remplacée (seulement complétée si elle manque) ; chaque guilde corrige les siennes.
    if (str(b.locale, 8) !== "frFR") return json({ ok: true, n: 0 });
    if (await tooMany("items:" + g.id, 40, 3600)) return fail("Trop d'envois d'objets cette heure-ci", 429);
    const list = b.items && typeof b.items === "object" ? Object.entries(b.items).slice(0, 9000) : [];
    const sub: Record<number, { name_fr: string; req_level: number | null; appearance_id: number | null }> = {};
    for (const [k, v] of list) {
      const id = Number(k);
      if (!Number.isInteger(id) || id <= 0 || id > 10_000_000 || typeof v !== "string") continue;
      const [name, lvl, app] = v.split("~");
      const n = (name ?? "").trim();
      if (!n || n.length > 90 || /[<>|]/.test(n)) continue;
      const l = Number(lvl), ap = Number(app);
      sub[id] = { name_fr: n, req_level: lvl !== "" && Number.isInteger(l) && l >= 0 && l <= 70 ? l : null,
        appearance_id: Number.isInteger(ap) && ap > 0 && ap < 10_000_000 ? ap : null };
    }
    // Marchands : « prix en cuivre~valeur:monnaie/…~grade requis »
    const vend = b.vendor && typeof b.vendor === "object" ? Object.entries(b.vendor).slice(0, 3000) : [];
    const vsub: Record<number, { vendor_cost: string; rank_req: string | null }> = {};
    for (const [k, v] of vend) {
      const id = Number(k);
      if (!Number.isInteger(id) || id <= 0 || id > 10_000_000 || typeof v !== "string" || v.length > 300 || /[<>|]/.test(v)) continue;
      const [price, costs, rank] = v.split("~");
      if (!/^\d+$/.test(price ?? "") || !/^(\d+:[^/]+(\/\d+:[^/]+)*)?$/.test(costs ?? "")) continue;
      vsub[id] = { vendor_cost: `${price}~${costs ?? ""}`, rank_req: (rank ?? "").trim().slice(0, 80) || null };
    }
    const ids = [...new Set([...Object.keys(sub), ...Object.keys(vsub)].map(Number))];
    const have = new Map<number, any>();
    for (let i = 0; i < ids.length; i += 1000) {
      const { data } = await sb.from("wf_client_items").select("id,name_fr,req_level,appearance_id,vendor_cost,rank_req,by_guild").in("id", ids.slice(i, i + 1000));
      for (const h of data ?? []) have.set(h.id, h);
    }
    const rows: any[] = [];
    let kept = 0;
    for (const id of ids) {
      const h = have.get(id), s = sub[id], v = vsub[id];
      const mineRow = !h || !h.by_guild || h.by_guild === g.id;
      // Valeur d'une autre guilde : gardée ; seule une valeur absente est complétée
      const pick = (field: string, present: boolean, val: unknown) => !present ? (h?.[field] ?? null)
        : mineRow ? (val ?? null) : (h?.[field] ?? val ?? null);
      const row = {
        id,
        name_fr: pick("name_fr", !!s, s?.name_fr), req_level: pick("req_level", !!s, s?.req_level), appearance_id: pick("appearance_id", !!s, s?.appearance_id),
        vendor_cost: pick("vendor_cost", !!v, v?.vendor_cost), rank_req: pick("rank_req", !!v, v?.rank_req),
        by_guild: mineRow ? g.id : h.by_guild, updated_at: nowIso(),
      };
      const same = h && ["name_fr", "req_level", "appearance_id", "vendor_cost", "rank_req"].every((f) => (h[f] ?? null) === ((row as any)[f] ?? null));
      if (same) { if (!mineRow) kept++; continue; }
      if (!mineRow) kept++;
      rows.push(row);
    }
    for (let i = 0; i < rows.length; i += 500) {
      const { error } = await sb.from("wf_client_items").upsert(rows.slice(i, i + 500), { onConflict: "id" });
      if (error) return fail(error.message, 500);
    }
    return json({ ok: true, n: Object.keys(sub).length, vendor: Object.keys(vsub).length, written: rows.length, kept });
  }

  if (action === "post") {
    const kind = str(b.kind, 10);
    if (!KINDS.has(kind)) return fail("Type inconnu");
    if (OFFICER_KINDS.has(kind) && !officer) return fail("Réservé aux officiers", 403);
    const author = str(b.author, 40);
    if (!author) return fail("Indique ton personnage");
    // Signature : avec un jeton personnel, seulement un de tes personnages ; avec un code commun, un membre de la guilde
    const k = author.toLowerCase();
    let okAuthor = a.chars.some((c) => c.toLowerCase() === k);
    if (!okAuthor && myAccount) {
      const { data } = await sb.from("wf_guild_chars").select("name").eq("guild_id", g.id).eq("account", myAccount).limit(60);
      okAuthor = (data ?? []).some((c: any) => String(c.name).toLowerCase() === k);
    }
    if (!okAuthor && !a.tokenHash) {
      okAuthor = inList(await guildNames(g.id), author);
      if (!okAuthor) {
        const { data } = await sb.from("wf_guild_chars").select("name").eq("guild_id", g.id).limit(1000);
        okAuthor = (data ?? []).some((c: any) => String(c.name).toLowerCase() === k);
      }
    }
    if (!okAuthor) return fail("Ce personnage n'est pas à toi (ou pas dans la guilde)", 403);
    const row = { guild_id: g.id, kind, author, owner, title: str(b.title, 120) || null, body: str(b.body, 2000) || null,
      data: b.data && typeof b.data === "object" && JSON.stringify(b.data).length < 20_000 ? b.data : {},
      parent_id: Number.isInteger(b.parent_id) ? b.parent_id : null };
    if (row.parent_id) {
      const { data: p } = await sb.from("wf_guild_posts").select("id").eq("id", row.parent_id).eq("guild_id", g.id).maybeSingle();
      if (!p) return fail("Message introuvable");
    }
    // Limites : 60 messages par heure pour chacun, 1 000 pour toute la guilde
    if (await tooMany("post:" + g.id + ":" + (owner || ip), 60, 3600)) return fail("Trop de messages cette heure-ci", 429);
    const { count } = await sb.from("wf_guild_posts").select("id", { count: "exact", head: true })
      .eq("guild_id", g.id).gte("created_at", new Date(Date.now() - 3600e3).toISOString());
    if ((count ?? 0) > 1000) return fail("Trop de messages cette heure-ci", 429);
    const { error } = await sb.from("wf_guild_posts").insert(row);
    if (error) return fail(error.message, 500);
    return json({ ok: true, posts: await posts(g.id, owner) });
  }

  if (action === "update") {
    const id = Number(b.id);
    const { data: p } = await sb.from("wf_guild_posts").select("*").eq("id", id).eq("guild_id", g.id).maybeSingle();
    if (!p) return fail("Message introuvable");
    const upd: Record<string, unknown> = { updated_at: nowIso() };
    // Membres : statut (prise en charge, terminé) et données (preneur, inscrits) ; officiers et auteur : tout.
    // L'auteur est reconnu par son compte ou son navigateur, jamais par le nom envoyé.
    const own = officer || (!!owner && p.owner === owner);
    if (b.status !== undefined) { if (!STATUSES.has(b.status)) return fail("Statut inconnu"); upd.status = b.status; }
    if (b.data && typeof b.data === "object" && JSON.stringify(b.data).length < 20_000) upd.data = { ...p.data, ...b.data };
    if ((b.body !== undefined || b.title !== undefined) && !own) return fail("Seul l'auteur ou un officier peut modifier ce message", 403);
    if (own && b.body !== undefined) upd.body = str(b.body, 2000) || null;
    if (own && b.title !== undefined) upd.title = str(b.title, 120) || null;
    if (p.kind === "plan" && !officer && (upd.body !== undefined || upd.title !== undefined)) return fail("Réservé aux officiers", 403);
    await sb.from("wf_guild_posts").update(upd).eq("id", id).eq("guild_id", g.id);
    return json({ ok: true, posts: await posts(g.id, owner) });
  }

  if (action === "delete") {
    const id = Number(b.id);
    const { data: p } = await sb.from("wf_guild_posts").select("owner").eq("id", id).eq("guild_id", g.id).maybeSingle();
    if (!p) return fail("Message introuvable");
    if (!officer && !(owner && p.owner === owner)) return fail("Seul l'auteur ou un officier peut supprimer", 403);
    await sb.from("wf_guild_posts").delete().eq("id", id).eq("guild_id", g.id);
    return json({ ok: true, posts: await posts(g.id, owner) });
  }

  if (action === "secret") {
    // Code de guilde de l'addon, envoyé par le synchroniseur d'un officier (nouveau code : premier tirage, ou un membre
    // a quitté la guilde). L'espace est relié au nom de la guilde en jeu ; les accès des membres partis sont révoqués.
    const guild = str(b.guild, 60), region = regionOf(b.region), t = Number(b.t);
    const m = secretOf(b.proof), o = secretOf(b.officerProof);
    if (!guild || nameKey(guild) !== nameKey(g.name)) return fail("Ce code vient d'une autre guilde que cet espace", 409);
    if (!m || !o || !validT(t)) return fail("Code de guilde invalide");
    // Autorisé : un officier ; celui qui connaît le code des officiers enregistré (actuel ou précédent gardé par
    // l'addon) ; ou, pour le premier code d'un espace d'avant le code de guilde, un membre déjà connecté
    const knows = await matchAny(g.id, "o:", proofList(b.oldOfficerProofs, o), g.officer_secret_hash);
    const first = !!g.legacy && !g.secret_hash;
    if (!officer && !knows && !first) return fail("Réservé aux officiers", 403);
    let r;
    try { r = await registerKey(g, guild, region, t, m, o, str(b.roster, 60000), a.tokenHash); } catch (e) { return fail(String((e as Error).message), 500); }
    // Ton synchroniseur a le code des officiers : son accès devient celui d'un officier
    let newRole = role;
    if (a.tokenHash && !officer && (knows || first)) {
      await sb.from("wf_guild_tokens").update({ role: "officer" }).eq("guild_id", g.id).eq("token_hash", a.tokenHash);
      newRole = "officer";
    }
    return json({ ok: true, ...r, role: newRole });
  }

  if (action === "tokens" || action === "revoke") {
    // Synchroniseurs connectés à l'espace (officiers) ; « revoke » : en couper un
    if (!officer) return fail("Réservé aux officiers", 403);
    if (action === "revoke") {
      const id = Number(b.id);
      if (!Number.isInteger(id)) return fail("Accès inconnu");
      await sb.from("wf_guild_tokens").delete().eq("guild_id", g.id).eq("id", id);
    }
    const { data } = await sb.from("wf_guild_tokens").select("id,token_hash,char_name,chars,role,created_at,last_used_at")
      .eq("guild_id", g.id).order("created_at", { ascending: false }).limit(500);
    return json({ ok: true, tokens: (data ?? []).map((t: any) => ({ id: t.id, char: t.char_name, chars: t.chars || t.char_name, role: t.role,
      created_at: t.created_at, last_used_at: t.last_used_at, me: t.token_hash === a.tokenHash })) });
  }

  if (action === "codes") {
    if (!officer) return fail("Réservé aux officiers", 403);
    const upd: Record<string, string> = {};
    const mc = str(b.memberCode, 64), oc = str(b.officerCode, 64);
    if (mc) { if (mc.length < 6) return fail("Code membre trop court"); upd.member_hash = await hash(g.id, mc); }
    if (oc) { if (oc.length < 6) return fail("Code officier trop court"); upd.officer_hash = await hash(g.id, oc); }
    if (mc && oc && mc === oc) return fail("Les deux codes doivent être différents");
    let revoked = 0;
    if (Object.keys(upd).length) {
      await sb.from("wf_guilds").update(upd).eq("id", g.id);
      // Codes changés : tous les accès personnels sont coupés (sauf le tien). Les synchroniseurs des membres se
      // reconnectent seuls avec le code de guilde de l'addon ; un joueur parti ne le peut plus.
      let q = sb.from("wf_guild_tokens").delete().eq("guild_id", g.id);
      if (a.tokenHash) q = q.neq("token_hash", a.tokenHash);
      const { data } = await q.select("token_hash");
      revoked = (data ?? []).length;
    }
    return json({ ok: true, revoked });
  }

  return fail("Action inconnue");
}
