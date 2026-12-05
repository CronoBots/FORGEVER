// WOWFOREVER — retrouve les objets derrière des numéros d'apparence (transmogrification) via l'API Blizzard.
// GET ?ids=134067,134069 → pour chaque apparence : objets qui la portent (WoW Forever d'abord, sinon jeu actuel).
// Lecture seule, aucune donnée enregistrée.
const API = "https://eu.api.blizzard.com";
const NAMESPACES = ["static-forever-eu", "static-eu"];

let cached: { tok: string; exp: number } | null = null;
async function token(): Promise<string> {
  if (cached && cached.exp > Date.now()) return cached.tok;
  const id = Deno.env.get("BLIZZARD_CLIENT_ID")!;
  const secret = Deno.env.get("BLIZZARD_CLIENT_SECRET")!;
  const r = await fetch("https://oauth.battle.net/token", {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(`${id}:${secret}`), "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
  });
  if (!r.ok) throw new Error(`token ${r.status}`);
  const j = await r.json();
  cached = { tok: j.access_token, exp: Date.now() + (j.expires_in - 60) * 1000 };
  return cached.tok;
}

async function get(path: string, ns: string, tok: string): Promise<any> {
  const r = await fetch(`${API}${path}${path.includes("?") ? "&" : "?"}namespace=${ns}&locale=fr_FR`, { headers: { Authorization: `Bearer ${tok}` } });
  if (!r.ok) return { _status: r.status };
  return await r.json();
}

Deno.serve(async (req) => {
  const u = new URL(req.url);
  const ids = (u.searchParams.get("ids") || "").split(",").map((x) => parseInt(x, 10)).filter((x) => x > 0).slice(0, 20);
  const kind = u.searchParams.get("kind") || "item-appearance";
  if (!ids.length) return new Response(JSON.stringify({ error: "ids manquants" }), { status: 400 });
  const tok = await token();
  const out: Record<string, unknown> = {};
  await Promise.all(ids.map(async (id) => {
    const res: Record<string, unknown> = {};
    for (const ns of NAMESPACES) {
      const a = await get(`/data/wow/${kind}/${id}`, ns, tok);
      if (a._status) { res[ns] = { status: a._status }; continue; }
      res[ns] = {
        slot: a.slot?.name ?? a.slot?.type ?? null,
        subclass: a.item_subclass?.name ?? null,
        displayId: a.item_display_info_id ?? null,
        items: (a.items || []).map((i: any) => ({ id: i.id, name: i.name })),
      };
    }
    out[id] = res;
  }));
  return new Response(JSON.stringify(out), { headers: { "Content-Type": "application/json" } });
});
