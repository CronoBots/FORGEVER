// WOWFOREVER — objets et disponibilité tirés des fichiers du jeu.
// L'API Blizzard (namespace static-forever-eu, build 1.60.1.70399) n'a qu'une partie des objets de Forever
// (beaucoup répondent 404) et ne dit pas lesquels sont obtenables (son Journal d'aventure est vide).
// Source : la base de WoWSims Forever (open source, MIT), générée à partir des fichiers du jeu et de leurs
// correctifs, avec la phase de chaque objet déduite de ses sources (butin, quêtes, artisanat, vendeurs, réputation) :
//   phase 1 = obtenable avec le contenu ouvert ; phase 2 = pas encore en jeu (anciens raids, rangs JcJ…).
import { createClient } from "npm:@supabase/supabase-js@2";

const REPO = "wowsims/forever";
const BRANCH = "master";
// Contenu annoncé mais pas encore ouvert : son butin n'est disponible qu'à partir de la date indiquée.
const SCHEDULED = [
  { date: "2026-12-09", zones: [2159], factions: [2819] }, // Onyxia, et les Veilleurs (raid Hyjal)
];
const PROFESSIONS: Record<number, string> = {
  1: "Alchimie", 2: "Forge", 3: "Enchantement", 4: "Ingénierie", 5: "Herboristerie", 6: "Calligraphie",
  8: "Travail du cuir", 9: "Minage", 10: "Dépeçage", 11: "Couture",
};
const REP: Record<number, string> = { 4: "neutre", 5: "amical", 6: "honoré", 7: "révéré", 8: "exalté" };
const QUALITY = ["POOR", "COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY", "ARTIFACT", "HEIRLOOM"];
// proto.Stat de WoWSims -> noms de stats de l'API Blizzard (ceux que le site connaît déjà)
const STAT: Record<string, string> = {
  0: "STRENGTH", 1: "AGILITY", 2: "STAMINA", 3: "INTELLECT", 6: "BONUS_STAT_ARCANE_DAMAGE_DONE",
  7: "BONUS_STAT_FIRE_DAMAGE_DONE", 8: "BONUS_STAT_FROST_DAMAGE_DONE", 9: "BONUS_STAT_HOLY_DAMAGE_DONE",
  10: "BONUS_STAT_NATURE_DAMAGE_DONE", 11: "BONUS_STAT_SHADOW_DAMAGE_DONE", 12: "SPELL_PENETRATION", 13: "SPIRIT",
  14: "ATTACK_POWER", 15: "RANGED_ATTACK_POWER", 16: "FERAL_ATTACK_POWER", 17: "HIT_RATING", 18: "CRIT_RATING",
  19: "HASTE_RATING", 21: "EXPERTISE_RATING", 22: "DEFENSE_SKILL_RATING", 23: "BLOCK_RATING", 24: "BLOCK_VALUE",
  25: "DODGE_RATING", 26: "PARRY_RATING", 28: "EXTRA_ARMOR", 31: "MANA_REGENERATION", 32: "ARCANE_RESISTANCE",
  33: "FIRE_RESISTANCE", 34: "FROST_RESISTANCE", 35: "NATURE_RESISTANCE", 36: "SHADOW_RESISTANCE", 39: "HEALTH_REGEN",
};
const SLOT: Record<number, string> = {
  1: "HEAD", 2: "NECK", 3: "SHOULDER", 4: "CLOAK", 5: "CHEST", 6: "WRIST", 7: "HAND", 8: "WAIST", 9: "LEGS",
  10: "FEET", 11: "FINGER", 12: "TRINKET",
};
// Sous-classes d'armes Blizzard : [une main, deux mains]
const WEAPON_SUB: Record<number, [number, number]> = {
  1: [0, 1], 2: [15, 15], 3: [13, 13], 4: [4, 5], 6: [6, 6], 8: [10, 10], 9: [7, 8],
};
const RANGED: Record<number, [string, number, number]> = { // type, classe, sous-classe
  1: ["RANGED", 2, 2], 2: ["RANGEDRIGHT", 2, 18], 3: ["RANGEDRIGHT", 2, 3], 4: ["THROWN", 2, 16],
  5: ["RANGEDRIGHT", 2, 19], 6: ["RELIC", 4, 8], 7: ["RELIC", 4, 7], 8: ["RELIC", 4, 9],
};

function shape(it: any) {
  let inv: string | null = SLOT[it.type] ?? null, cls = 4, sub = it.armorType ?? 0;
  if (it.type === 13) {
    const wt = it.weaponType, ht = it.handType;
    if (wt === 7) { inv = "SHIELD"; cls = 4; sub = 6; }
    else if (wt === 5) { inv = "HOLDABLE"; cls = 4; sub = 0; }
    else {
      inv = ht === 4 ? "TWOHWEAPON" : ht === 1 ? "WEAPONMAINHAND" : ht === 3 ? "WEAPONOFFHAND" : "WEAPON";
      cls = 2; sub = (WEAPON_SUB[wt] ?? [0, 0])[ht === 4 ? 1 : 0];
    }
  } else if (it.type === 14) {
    const r = RANGED[it.rangedWeaponType];
    if (r) [inv, cls, sub] = r;
  }
  return { inv, cls, sub };
}

async function blizzardToken(): Promise<string> {
  const id = Deno.env.get("BLIZZARD_CLIENT_ID")!, secret = Deno.env.get("BLIZZARD_CLIENT_SECRET")!;
  const r = await fetch("https://oauth.battle.net/token", {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(`${id}:${secret}`), "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
  });
  if (!r.ok) throw new Error(`token ${r.status}`);
  return (await r.json()).access_token;
}

// Noms français des enchantements manquants. L'API n'expose pas ces sorts dans Forever, mais elle a
// l'objet qui porte l'enchantement (parchemin, formule, kit) : « Formule : Enchantement d'arme (Croisé) ».
async function frenchEnchantNames(): Promise<number> {
  const { data } = await sb.from("wf_enchants").select("key,item_id").is("name_fr", null).not("item_id", "is", null);
  const rows: { key: string; item_id: number }[] = data ?? [];
  if (!rows.length) return 0;
  const tok = await blizzardToken();
  const names: { key: string; name_fr: string }[] = [];
  for (let i = 0; i < rows.length; i += 8) {
    await Promise.all(rows.slice(i, i + 8).map(async (row) => {
      const r = await fetch(`https://eu.api.blizzard.com/data/wow/item/${row.item_id}?namespace=static-forever-eu&locale=fr_FR`,
        { headers: { Authorization: `Bearer ${tok}` } });
      if (!r.ok) return;
      const j = await r.json();
      const n = String(j?.name ?? "").replace(/^(Formule|Parchemin|Parchemin d'enchantement|Recette)\s*:\s*/i, "").trim();
      if (n) names.push({ key: row.key, name_fr: n.charAt(0).toUpperCase() + n.slice(1) });
    }));
  }
  if (names.length) await sb.rpc("wf_set_enchant_names", { payload: names });
  return names.length;
}

const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

Deno.serve(async (req) => {
  const force = new URL(req.url).searchParams.get("force") === "1";
  const head = await fetch(`https://api.github.com/repos/${REPO}/commits/${BRANCH}`, {
    headers: { Accept: "application/vnd.github+json", "User-Agent": "wowforever-sync" },
  });
  if (!head.ok) return Response.json({ ok: false, error: `github ${head.status}` }, { status: 502 });
  const sha: string = (await head.json()).sha;
  const { data: state } = await sb.from("wf_sync").select("sources_commit").eq("id", "sources").single();
  if (!force && state?.sources_commit === sha) return Response.json({ ok: true, msg: "déjà à jour", sha });

  const r = await fetch(`https://raw.githubusercontent.com/${REPO}/${sha}/assets/database/db.json`);
  if (!r.ok) return Response.json({ ok: false, error: `db.json ${r.status}` }, { status: 502 });
  const db = await r.json();

  const zones = new Map<number, string>(db.zones.map((z: any) => [z.id, z.name]));
  const npcs = new Map<number, string>(db.npcs.map((n: any) => [n.id, n.name]));
  const factions = new Map<number, string>((db.factions ?? []).map((f: any) => [f.id, f.name]));

  function srcList(srcs: any[]) {
    const out: any[] = [];
    for (const s of srcs) {
      if (out.length >= 4) break;
      const [t, v] = Object.entries(s)[0] as [string, any];
      if (t === "drop") out.push({ t: "drop", z: zones.get(v.zoneId) ?? null, n: npcs.get(v.npcId) ?? null });
      else if (t === "quest") out.push({ t: "quest", n: v.name ?? null, z: zones.get(v.zoneId) ?? null });
      else if (t === "soldBy") out.push({ t: "vendor", n: v.npcName ?? null, z: zones.get(v.zoneId) ?? null });
      else if (t === "crafted") out.push({ t: "craft", n: PROFESSIONS[v.profession] ?? null });
      else if (t === "rep") out.push({ t: "rep", n: factions.get(v.repFactionId) ?? null, l: REP[v.repLevel] ?? null });
      else if (t === "pvp") out.push({ t: "pvp" });
    }
    return out;
  }

  const rows = db.items.map((it: any) => {
    const srcs: any[] = it.sources ?? [];
    const out: any[] = [];
    let gatedDate: string | null = null, anyOpen = srcs.length === 0;
    for (const s of srcs) {
      const [t, v] = Object.entries(s)[0] as [string, any];
      const sched = SCHEDULED.find((x) =>
        (t === "drop" && x.zones.includes(v.zoneId)) || (t === "rep" && x.factions.includes(v.repFactionId)));
      if (sched) gatedDate = gatedDate && gatedDate < sched.date ? gatedDate : sched.date; else anyOpen = true;
    }
    out.push(...srcList(srcs));
    const so = it.scalingOptions?.["0"] ?? {};
    const raw: Record<string, number> = so.stats ?? {};
    const stats: Record<string, number> = {};
    // 4 = soins, 5 = dégâts des sorts : égaux = « puissance des sorts » (dégâts et soins)
    const heal = raw["4"] ?? 0, dmg = raw["5"] ?? 0;
    if (heal && heal === dmg) stats.SPELL_POWER = heal;
    else { if (heal) stats.SPELL_HEALING_DONE = heal; if (dmg) stats.SPELL_DAMAGE_DONE = dmg; }
    for (const [k, v] of Object.entries(raw)) if (STAT[k] && v) stats[STAT[k]] = v;
    const { inv, cls, sub } = shape(it);
    return {
      id: it.id, name: it.name, quality: QUALITY[it.quality ?? 1], ilvl: so.ilvl ?? null, req_level: it.reqLvl ?? null,
      inventory_type: inv, item_class: cls, item_subclass: sub, stats, armor: raw["27"] ?? null,
      dps: so.unroundedDps ?? null, speed: it.weaponSpeed ?? null, allowed: it.classAllowlist ?? null, icon: it.icon ?? null,
      phase: it.phase ?? 2, available_from: it.phase === 1 && !anyOpen && gatedDate ? gatedDate : null, sources: out,
    };
  });

  let updated = 0;
  for (let i = 0; i < rows.length; i += 800) {
    const { data, error } = await sb.rpc("wf_apply_gamedata", { payload: rows.slice(i, i + 800), reset: i === 0 });
    if (error) return Response.json({ ok: false, error: error.message, updated }, { status: 500 });
    updated += data as number;
  }
  // Enchantements : stats des fichiers du jeu, noms français via l'API Blizzard
  const ench = (db.enchants ?? []).map((e: any) => {
    const st: Record<string, number> = {};
    const arr: number[] = e.stats ?? [];
    const heal = arr[4] ?? 0, dmg = arr[5] ?? 0;
    if (heal && heal === dmg) st.SPELL_POWER = heal;
    else { if (heal) st.SPELL_HEALING_DONE = heal; if (dmg) st.SPELL_DAMAGE_DONE = dmg; }
    arr.forEach((v, i) => { if (v && STAT[String(i)]) st[STAT[String(i)]] = v; });
    return {
      key: `${e.spellId}:${e.type}:${e.enchantType ?? 0}`, spell_id: e.spellId, effect_id: e.effectId, item_id: e.itemId ?? null,
      name_en: e.name, slot_type: e.type, extra_types: e.extraTypes ?? null, enchant_type: e.enchantType ?? 0, stats: st,
      phase: e.phase ?? 2, sources: srcList(e.sources ?? []), icon: e.icon ?? null,
    };
  });
  const uniq = [...new Map(ench.map((e: any) => [e.key, e])).values()]; // une ligne par sort et emplacement
  const { error: eErr } = await sb.rpc("wf_apply_enchants", { payload: uniq });
  if (eErr) return Response.json({ ok: false, error: eErr.message, updated }, { status: 500 });
  let named = 0;
  try { named = await frenchEnchantNames(); } catch (_) { /* les noms anglais restent */ }

  const msg = `${rows.length} objets et ${uniq.length} enchantements des fichiers du jeu (WoWSims ${sha.slice(0, 7)}), ${updated} objets écrits, ${named} noms FR`;
  await sb.from("wf_sync").update({ sources_commit: sha, last_run_at: new Date().toISOString(), last_message: msg }).eq("id", "sources");
  return Response.json({ ok: true, msg });
});
