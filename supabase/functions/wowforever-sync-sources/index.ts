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

function toStats(raw: Record<string, number> | number[]): Record<string, number> {
  const get = (k: number) => Array.isArray(raw) ? raw[k] ?? 0 : (raw as any)[String(k)] ?? 0;
  const st: Record<string, number> = {};
  const heal = get(4), dmg = get(5);
  if (heal && heal === dmg) st.SPELL_POWER = heal;
  else { if (heal) st.SPELL_HEALING_DONE = heal; if (dmg) st.SPELL_DAMAGE_DONE = dmg; }
  const entries = Array.isArray(raw) ? raw.map((v, i) => [String(i), v] as [string, number]) : Object.entries(raw);
  for (const [k, v] of entries) if (STAT[k] && v) st[STAT[k]] = v;
  return st;
}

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

// Convertit un texte de bonus officiel (FR) en stats. Ne renvoie rien si le texte n'est pas un bonus de stats sûr.
// Conversions officielles (gtCombatRatings, fichiers du jeu Forever) : 1 % = toucher 10, critique 14, hâte 10,
// expertise 10, esquive 12, parade 15, blocage 5 ; 1 point de défense = 1 de score de défense.
function parseBonusFr(text: string): Record<string, number> {
  const t = text.replace(/^(?:\(\d+\)\s*)?(?:Complet|Ensemble)\s*:\s*/i, "").replace(/[’]/g, "'").replace(/ /g, " ").trim();
  const num = (s: string) => Number(s.replace(",", "."));
  const st: Record<string, number> = {};
  const add = (k: string, v: number) => { st[k] = (st[k] ?? 0) + v; };
  let m: RegExpMatchArray | null;
  const PRIMARY: Record<string, string> = { "force": "STRENGTH", "agilité": "AGILITY", "endurance": "STAMINA", "intelligence": "INTELLECT", "esprit": "SPIRIT" };
  // +N à la Force / +N en Endurance / +N à l'Esprit / Force augmentée de N
  if ((m = t.match(/^\+(\d+) (?:à la |à l'|en |d')?(force|agilité|endurance|intelligence|esprit)\.?$/i))) { add(PRIMARY[m[2].toLowerCase()], num(m[1])); return st; }
  if ((m = t.match(/^(force|agilité|endurance|intelligence|esprit) augmentée? de (\d+)\.?$/i))) { add(PRIMARY[m[1].toLowerCase()], num(m[2])); return st; }
  if ((m = t.match(/^\+(\d+) à toutes les caractéristiques\.?$/i))) { for (const k of Object.values(PRIMARY)) add(k, num(m[1])); return st; }
  // Défense
  if ((m = t.match(/^défense augmentée de (\d+)\.?$/i)) || (m = t.match(/^\+(\d+) (?:à la |en )défense\.?$/i))) { add("DEFENSE_SKILL_RATING", num(m[1])); return st; }
  // Puissance d'attaque
  if ((m = t.match(/^\+(\d+) à la puissance d'attaque à distance\.?$/i))) { add("RANGED_ATTACK_POWER", num(m[1])); return st; }
  if ((m = t.match(/^\+(\d+) à la puissance d'attaque\.?$/i)) || (m = t.match(/^augmente (?:votre |la )?puissance d'attaque de (\d+)(?: pour vous et votre familier)?\.?$/i))) { add("ATTACK_POWER", num(m[1])); return st; }
  // Toucher / critique (%)
  if (/toucher/i.test(t) && !/critique/i.test(t) && (m = t.match(/de (\d+(?:,\d+)?) ?%/))) { add("HIT_RATING", Math.round(num(m[1]) * 10)); return st; }
  if (/coup critique/i.test(t) && !/toucher/i.test(t) && !/soins|chance de soigner/i.test(t) && (m = t.match(/(\d+(?:,\d+)?) ?%/))) { add("CRIT_RATING", Math.round(num(m[1]) * 14)); return st; }
  if (/esquiver/i.test(t) && (m = t.match(/(\d+(?:,\d+)?) ?%/))) { add("DODGE_RATING", Math.round(num(m[1]) * 12)); return st; }
  if (/parer/i.test(t) && (m = t.match(/(\d+(?:,\d+)?) ?%/))) { add("PARRY_RATING", Math.round(num(m[1]) * 15)); return st; }
  if (/^augmente vos chances de bloquer/i.test(t) && (m = t.match(/(\d+(?:,\d+)?) ?%/))) { add("BLOCK_RATING", Math.round(num(m[1]) * 5)); return st; }
  // Sorts
  if ((m = t.match(/soins.*?maximum de (\d+).*dégâts.*?maximum de (\d+)/i))) { add("SPELL_HEALING_DONE", num(m[1])); add("SPELL_DAMAGE_DONE", num(m[2])); return st; }
  if (/dégâts et (?:les )?soins/i.test(t) && (m = t.match(/(?:maximum de|de) (\d+)/i))) { add("SPELL_POWER", num(m[1])); return st; }
  if (/^augmente les soins/i.test(t) && !/dégâts/i.test(t) && (m = t.match(/(?:maximum de|de) (\d+)/i))) { add("SPELL_HEALING_DONE", num(m[1])); return st; }
  const SCHOOL: Record<string, string> = { "feu": "FIRE", "givre": "FROST", "ombre": "SHADOW", "nature": "NATURE", "arcanes": "ARCANE", "sacré": "HOLY" };
  if ((m = t.match(/dégâts infligés par les sorts et effets (?:de |du |d'|des )(feu|givre|ombre|nature|arcanes|sacré).*?(?:maximum de|de) (\d+)/i))) { add(`BONUS_STAT_${SCHOOL[m[1].toLowerCase()]}_DAMAGE_DONE`, num(m[2])); return st; }
  if (/^augmente les dégâts infligés par les sorts/i.test(t) && (m = t.match(/(?:maximum de|de) (\d+)/i))) { add("SPELL_DAMAGE_DONE", num(m[1])); return st; }
  // Mana
  if ((m = t.match(/^rend (\d+) points? de mana toutes les 5 s(?:ec)?\.?$/i))) { add("MANA_REGENERATION", num(m[1])); return st; }
  if ((m = t.match(/^rend (\d+) points? de vie toutes les 5 s(?:ec)?\.?$/i))) { add("HEALTH_REGEN", num(m[1])); return st; }
  // Armure
  if ((m = t.match(/^\+(\d+) (?:à l'|en )armure\.?$/i)) || (m = t.match(/^armure augmentée de (\d+)\.?$/i))) { add("EXTRA_ARMOR", num(m[1])); return st; }
  return st;
}

// Valeur moyenne d'un effet à stats : « Utiliser » = durée / temps de recharge ; proc à N par minute = 1 - e^(-N·durée).
// Les procs à chance fixe dépendent de la vitesse d'attaque : non estimés.
function effectUptime(e: any): number | null {
  const dur = (e.effectDurationMs ?? 0) / 1000;
  if (!dur) return null;
  if (e.onUse?.cooldownMs) return Math.min(1, dur / Math.max(dur, e.onUse.cooldownMs / 1000));
  if (e.proc?.ppm && !e.proc.icdMs) return 1 - Math.exp(-e.proc.ppm * dur / 60);
  return null;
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
  // Fichier brut (pas l'API GitHub, limitée par IP) ; on détecte les changements par empreinte du contenu.
  const r = await fetch(`https://raw.githubusercontent.com/${REPO}/${BRANCH}/assets/database/db.json`);
  if (!r.ok) return Response.json({ ok: false, error: `db.json ${r.status}` }, { status: 502 });
  const text = await r.text();
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  const sha = [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
  const { data: state } = await sb.from("wf_sync").select("sources_commit").eq("id", "sources").single();
  if (!force && state?.sources_commit === sha) return Response.json({ ok: true, msg: "déjà à jour", sha });
  const db = JSON.parse(text);

  const zones = new Map<number, string>(db.zones.map((z: any) => [z.id, z.name]));
  const npcs = new Map<number, string>(db.npcs.map((n: any) => [n.id, n.name]));
  const factions = new Map<number, string>((db.factions ?? []).map((f: any) => [f.id, f.name]));

  function srcList(srcs: any[]) {
    const out: any[] = [];
    for (const s of srcs) {
      if (out.length >= 4) break;
      const [t, v] = Object.entries(s)[0] as [string, any];
      if (t === "drop") out.push({ t: "drop", z: zones.get(v.zoneId) ?? null, n: npcs.get(v.npcId) ?? null });
      else if (t === "quest") out.push({ t: "quest", n: v.name ?? null, z: zones.get(v.zoneId) ?? null, f: v.faction || null });
      else if (t === "soldBy") out.push({ t: "vendor", n: v.npcName ?? null, z: zones.get(v.zoneId) ?? null, f: v.faction || null });
      else if (t === "crafted") out.push({ t: "craft", n: PROFESSIONS[v.profession] ?? null });
      else if (t === "rep") out.push({ t: "rep", n: factions.get(v.repFactionId) ?? null, l: REP[v.repLevel] ?? null, f: v.factionId || null });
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
    // Faction : restriction de l'objet, sinon toutes ses sources réservées à la même faction (vendeurs, quêtes, réputations)
    let faction: number | null = it.factionRestriction || null;
    if (!faction && srcs.length) {
      const fs = new Set<number | null>(srcs.map((s: any) => {
        const [t, v] = Object.entries(s)[0] as [string, any];
        return t === "soldBy" || t === "quest" ? (v.faction || null) : t === "rep" ? (v.factionId || null) : null;
      }));
      if (fs.size === 1 && !fs.has(null)) faction = [...fs][0];
    }
    const so = it.scalingOptions?.["0"] ?? {};
    const raw: Record<string, number> = so.stats ?? {};
    // 4 = soins, 5 = dégâts des sorts : égaux = « puissance des sorts » (dégâts et soins)
    const stats = toStats(raw);
    const { inv, cls, sub } = shape(it);
    // effets « Utiliser » / procs à stats, valeur moyenne estimée
    const effects: any[] = [];
    const effAvg: Record<string, number> = {};
    for (const e of it.itemEffects ?? []) {
      const est = e.scalingOptions?.["0"]?.stats ? toStats(e.scalingOptions["0"].stats) : {};
      const up = Object.keys(est).length ? effectUptime(e) : null;
      const name = String(e.buffName ?? "").replace(/\s*\(\d+\)$/, "");
      effects.push({ n: name, k: e.onUse ? "use" : e.proc ? "proc" : "equip", s: est, up: up == null ? null : Math.round(up * 1000) / 1000,
        cd: e.onUse?.cooldownMs ? e.onUse.cooldownMs / 1000 : null, d: e.effectDurationMs ? e.effectDurationMs / 1000 : null, ppm: e.proc?.ppm ?? null });
      if (up != null) for (const [k, v] of Object.entries(est)) effAvg[k] = Math.round(((effAvg[k] ?? 0) + v * up) * 10) / 10;
    }
    return {
      id: it.id, name: it.name, quality: QUALITY[it.quality ?? 1], ilvl: so.ilvl ?? null, req_level: it.reqLvl ?? null,
      inventory_type: inv, item_class: cls, item_subclass: sub, stats, armor: raw["27"] ?? null,
      dps: so.unroundedDps ?? null, speed: it.weaponSpeed ?? null, allowed: it.classAllowlist ?? null, icon: it.icon ?? null,
      set_id: it.setId ?? null, effects: effects.length ? effects : null, effect_stats: Object.keys(effAvg).length ? effAvg : null,
      faction,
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
    const st = toStats(e.stats ?? []);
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

  // Ensembles : membres d'après les fichiers du jeu, bonus d'après l'API officielle (texte FR converti en stats)
  const setMap = new Map<number, { name: string; ids: number[] }>();
  for (const it of db.items) {
    if (!it.setId) continue;
    if (!setMap.has(it.setId)) setMap.set(it.setId, { name: it.setName ?? null, ids: [] });
    setMap.get(it.setId)!.ids.push(it.id);
  }
  const setRows: any[] = [];
  let setsApi = 0;
  try {
    const tok = await blizzardToken();
    const ids = [...setMap.keys()];
    for (let i = 0; i < ids.length; i += 8) {
      await Promise.all(ids.slice(i, i + 8).map(async (sid) => {
        const g = setMap.get(sid)!;
        const row: any = { set_id: sid, name_fr: null, name_en: g.name, item_ids: g.ids, bonuses: null, source: "game" };
        const r = await fetch(`https://eu.api.blizzard.com/data/wow/item-set/${sid}?namespace=static-forever-eu&locale=fr_FR`,
          { headers: { Authorization: `Bearer ${tok}` } });
        if (r.ok) {
          const j = await r.json();
          row.name_fr = j?.name ?? null;
          row.bonuses = (j?.effects ?? []).map((e: any) => ({ c: e.required_count, t: e.display_string, s: parseBonusFr(String(e.display_string ?? "")) }));
          row.source = "api";
          setsApi++;
        }
        setRows.push(row);
      }));
    }
  } catch (_) { /* sans jeton : membres seulement */ }
  if (setRows.length) {
    const { error: sErr } = await sb.rpc("wf_apply_sets", { payload: setRows });
    if (sErr) return Response.json({ ok: false, error: sErr.message }, { status: 500 });
  }

  // Races jouables de Forever (API officielle) avec leur faction
  let races = 0;
  try {
    const tok = await blizzardToken();
    const idx = await fetch(`https://eu.api.blizzard.com/data/wow/playable-race/index?namespace=static-forever-eu&locale=fr_FR`,
      { headers: { Authorization: `Bearer ${tok}` } });
    const list: any[] = idx.ok ? (await idx.json())?.races ?? [] : [];
    const raceRows = await Promise.all(list.map(async (rc: any) => {
      const d = await fetch(`https://eu.api.blizzard.com/data/wow/playable-race/${rc.id}?namespace=static-forever-eu&locale=fr_FR`,
        { headers: { Authorization: `Bearer ${tok}` } });
      const j = d.ok ? await d.json() : null;
      const ft = j?.faction?.type;
      return { id: rc.id, name_fr: rc.name, faction: ft === "ALLIANCE" ? 1 : ft === "HORDE" ? 2 : null };
    }));
    if (raceRows.length) { await sb.rpc("wf_apply_races", { payload: raceRows }); races = raceRows.length; }
  } catch (_) { /* races inchangées */ }

  const msg = `${rows.length} objets et ${uniq.length} enchantements des fichiers du jeu (WoWSims, empreinte ${sha.slice(0, 7)}), ${updated} objets écrits, ${named} noms FR, ${setRows.length} ensembles (${setsApi} avec bonus officiels), ${races} races`;
  await sb.from("wf_sync").update({ sources_commit: sha, last_run_at: new Date().toISOString(), last_message: msg }).eq("id", "sources");
  return Response.json({ ok: true, msg });
});
