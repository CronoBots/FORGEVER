"use strict";
// WOWFOREVER — site compagnon. Données (Supabase) : fichiers du jeu WoW Forever via WoWSims + API Blizzard.
const SUPABASE_URL = "https://pnizdddritizjbsksoir.supabase.co";
// Clé publique (lecture seule, protégée par les règles RLS). Ce n'est pas un secret.
const SUPABASE_KEY = "sb_publishable_FzetjMxWmdjSaTHWl1uZSg_HhMyErQI";

const CLASS_IDS = { WARRIOR: 1, PALADIN: 2, HUNTER: 3, ROGUE: 4, PRIEST: 5, SHAMAN: 7, MAGE: 8, WARLOCK: 9, DRUID: 11 };
const CLASS_FR = { WARRIOR: "Guerrier", PALADIN: "Paladin", HUNTER: "Chasseur", ROGUE: "Voleur", PRIEST: "Prêtre", SHAMAN: "Chaman", MAGE: "Mage", WARLOCK: "Démoniste", DRUID: "Druide" };

// Règles d'armure / d'armes de Classic (item_class 4 = armure, 2 = arme ; sous-classes Blizzard)
const ARMOR_OK = {
  WARRIOR: [0, 1, 2, 3, 4, 6], PALADIN: [0, 1, 2, 3, 4, 6, 7], HUNTER: [0, 1, 2, 3], ROGUE: [0, 1, 2],
  PRIEST: [0, 1], SHAMAN: [0, 1, 2, 3, 6, 9], MAGE: [0, 1], WARLOCK: [0, 1], DRUID: [0, 1, 2, 8],
};
const WEAPON_OK = {
  WARRIOR: [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18], PALADIN: [0, 1, 4, 5, 6, 7, 8],
  HUNTER: [0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 18], ROGUE: [2, 3, 4, 7, 13, 15, 16, 18],
  PRIEST: [4, 10, 15, 19], SHAMAN: [0, 1, 4, 5, 10, 13, 15], MAGE: [7, 10, 15, 19],
  WARLOCK: [7, 10, 15, 19], DRUID: [4, 5, 10, 13, 15],
};
// Ambidextrie (sort 674) chez le maître de classe de Forever : voleur au niveau 10, guerrier et chasseur au niveau 20.
// Le chaman ne l'a pas sur Forever (ni sort ni talent).
const DUAL_WIELD = new Set(["WARRIOR", "ROGUE", "HUNTER"]);
const DUAL_WIELD_LEVEL = { ROGUE: 10, WARRIOR: 20, HUNTER: 20 };
const canDW = (cls, lvl) => DUAL_WIELD.has(cls) && (lvl ?? (Number($("#maxlvl")?.value) || 60)) >= DUAL_WIELD_LEVEL[cls];
// Plafonds de toucher contre un boss (feuille de personnage du client Forever, mêmes valeurs que l'addon)
const HIT_CAPS = { melee: 8, ranged: 8, spell: 17 };
// Toucher hors équipement : celui du personnage importé (talents et race, lu dans le jeu par l'addon), sinon la race seule
// (Nain : +1 % de toucher dans les fichiers du jeu Forever). Il rapproche le plafond de l'équipement.
let CHAR_HIT = null, HIT_FORCE = null;
const RACE_HIT = { 3: { melee: 1, ranged: 1, spell: 0 } };
function baseHitInfo(profKey) {
  const p = PROFILES[profKey];
  if (!p?.hit) return { v: 0, src: null };
  if (HIT_FORCE) return { v: HIT_FORCE[p.hit] || 0, src: HIT_FORCE.src || "char" };
  if (CHAR_HIT && CHAR_HIT.cls === p.cls) return { v: CHAR_HIT[p.hit] || 0, src: "char" };
  const r = RACE_HIT[raceId()]?.[p.hit] || 0;
  return { v: r, src: r ? "race" : null };
}
const baseHit = (profKey) => baseHitInfo(profKey).v;
function withHit(b, fn) { const o = HIT_FORCE; HIT_FORCE = b; try { return fn(); } finally { HIT_FORCE = o; } }

const STAT_MAP = {
  STRENGTH: "STR", AGILITY: "AGI", STAMINA: "STA", INTELLECT: "INT", SPIRIT: "SPI",
  ATTACK_POWER: "AP", RANGED_ATTACK_POWER: "RAP", SPELL_POWER: "SP",
  HIT_RATING: "HIT", HIT_MELEE_RATING: "HIT", HIT_RANGED_RATING: "HIT", HIT_SPELL_RATING: "HIT",
  CRIT_RATING: "CRIT", CRIT_MELEE_RATING: "CRIT", CRIT_RANGED_RATING: "CRIT", CRIT_SPELL_RATING: "CRIT",
  HASTE_RATING: "HASTE", HASTE_MELEE_RATING: "HASTE", HASTE_SPELL_RATING: "HASTE",
  EXPERTISE_RATING: "EXP", DEFENSE_SKILL_RATING: "DEF", DODGE_RATING: "DODGE", PARRY_RATING: "PARRY",
  BLOCK_RATING: "BLOCK", BLOCK_VALUE: "BLOCKVAL", MANA_REGENERATION: "MP5", MANA_REGEN: "MP5",
  SPELL_DAMAGE_DONE: "SPDMG", BONUS_STAT_SPELL_DAMAGE_DONE: "SPDMG",
  SPELL_HEALING_DONE: "HEAL", BONUS_STAT_HEALING_DONE: "HEAL", EXTRA_ARMOR: "ARMOR", FERAL_ATTACK_POWER: "FAP",
};
const STAT_FR = {
  STRENGTH: "Force", AGILITY: "Agilité", STAMINA: "Endurance", INTELLECT: "Intelligence", SPIRIT: "Esprit",
  ATTACK_POWER: "PA", RANGED_ATTACK_POWER: "PA dist.", SPELL_POWER: "Puiss. sorts", HIT_RATING: "Toucher",
  CRIT_RATING: "Critique", HASTE_RATING: "Hâte", EXPERTISE_RATING: "Expertise", DEFENSE_SKILL_RATING: "Défense",
  DODGE_RATING: "Esquive", PARRY_RATING: "Parade", BLOCK_RATING: "Blocage", BLOCK_VALUE: "Val. blocage",
  MANA_REGENERATION: "Mana/5", FIRE_RESISTANCE: "Rés. feu", NATURE_RESISTANCE: "Rés. nature",
  FROST_RESISTANCE: "Rés. givre", SHADOW_RESISTANCE: "Rés. ombre", ARCANE_RESISTANCE: "Rés. arcanes",
  SPELL_DAMAGE_DONE: "Dégâts des sorts", SPELL_HEALING_DONE: "Soins", EXTRA_ARMOR: "Armure bonus", HEALTH_REGEN: "Vie/5",
  BONUS_STAT_FIRE_DAMAGE_DONE: "Dégâts de feu", BONUS_STAT_FROST_DAMAGE_DONE: "Dégâts de givre",
  BONUS_STAT_SHADOW_DAMAGE_DONE: "Dégâts d'ombre", BONUS_STAT_NATURE_DAMAGE_DONE: "Dégâts de nature",
  BONUS_STAT_ARCANE_DAMAGE_DONE: "Dégâts des arcanes", BONUS_STAT_HOLY_DAMAGE_DONE: "Dégâts du sacré",
  SPELL_PENETRATION: "Pénétration des sorts", FERAL_ATTACK_POWER: "PA en forme farouche",
};
// Bonus de dégâts d'une école : comptés comme dégâts des sorts pour les spés qui utilisent cette école
const SCHOOLS = {
  MAGE_ARCANE: ["ARCANE"], MAGE_ARCANE_FIRE: ["ARCANE", "FIRE"], MAGE_FIRE: ["FIRE"], MAGE_FROSTFIRE: ["FROST", "FIRE"],
  MAGE_FROST: ["FROST"], MAGE_FROST_AM: ["FROST"], WARLOCK_AFF: ["SHADOW"], WARLOCK_SMRUIN: ["SHADOW"],
  WARLOCK_DEMO: ["SHADOW"], WARLOCK_DEMO_FIRE: ["FIRE"], WARLOCK_DESTRO: ["FIRE", "SHADOW"],
  PRIEST_SHADOW: ["SHADOW"], SHAMAN_ELE: ["NATURE"], DRUID_BALANCE: ["NATURE", "ARCANE"], PALADIN_SHOCK: ["HOLY"],
};
const RATING_PER_PCT = { HIT: 10, CRIT: 14, HASTE: 10, EXP: 10 };

const SLOTS = [
  { id: 1, name: "Tête", types: ["HEAD"] }, { id: 2, name: "Cou", types: ["NECK"] },
  { id: 3, name: "Épaules", types: ["SHOULDER"] }, { id: 15, name: "Dos", types: ["CLOAK"] },
  { id: 5, name: "Torse", types: ["CHEST", "ROBE"] }, { id: 9, name: "Poignets", types: ["WRIST"] },
  { id: 10, name: "Mains", types: ["HAND"] }, { id: 6, name: "Taille", types: ["WAIST"] },
  { id: 7, name: "Jambes", types: ["LEGS"] }, { id: 8, name: "Pieds", types: ["FEET"] },
  { id: 11, name: "Doigts", types: ["FINGER"], pair: 12 }, { id: 13, name: "Bijoux", types: ["TRINKET"], pair: 14 },
  { id: 16, name: "Deux mains", types: ["TWOHWEAPON"] },
  { id: 161, name: "Main droite", types: ["WEAPON", "WEAPONMAINHAND"] },
  { id: 17, name: "Main gauche", types: ["WEAPONOFFHAND", "SHIELD", "HOLDABLE", "WEAPON"] },
  { id: 18, name: "Distance / relique", types: ["RANGED", "RANGEDRIGHT", "THROWN", "RELIC"] },
];
const EXPORT_SLOT_NAME = { 1: "Tête", 2: "Cou", 3: "Épaules", 15: "Dos", 5: "Torse", 9: "Poignets", 10: "Mains", 6: "Taille", 7: "Jambes", 8: "Pieds", 11: "Doigt 1", 12: "Doigt 2", 13: "Bijou 1", 14: "Bijou 2", 16: "Main droite", 17: "Main gauche", 18: "Distance" };
const EXPORT_ORDER = [1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18];
const QUALITY_RANK = { POOR: 0, COMMON: 1, UNCOMMON: 2, RARE: 3, EPIC: 4, LEGENDARY: 5, ARTIFACT: 6, HEIRLOOM: 7 };
// Icônes officielles Blizzard
const ICON = (name) => name ? `https://render.worldofwarcraft.com/eu/icons/56/${encodeURIComponent(name)}.jpg` : "";
// Enchantements : type d'emplacement WoWSims (proto.ItemType) -> emplacements du site
const ENCH_SLOT = { 1: [1], 3: [3], 4: [15], 5: [5], 6: [9], 7: [10], 9: [7], 10: [8], 13: [16, 161, 17], 14: [18] };
// Enchantements d'arme à effet (non chiffrables en stats), proposés aux spés de mêlée
const PROC_ENCHANTS = [1900, 803, 1898, 1894, 1899, 1897, 1896]; // Croisé, Arme ardente, Vol de vie, Froid glacial, Impie, Frappe/Impact supérieurs

let RACES = new Map();
let PROFILES = null, ORDER = [], ITEMS = [], BY_ID = new Map(), BY_TYPE = new Map(), ENCHANTS = [], ENCH_BY_EFFECT = new Map(), SETS = new Map();
const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const fmt = (n, d = 1) => Number(n).toLocaleString("fr", { minimumFractionDigits: d, maximumFractionDigits: d });

// Requête avec délai maximal et un nouvel essai (réseau mobile instable)
async function fetchRetry(url, init = {}, tries = 2, timeout = 20000) {
  for (let i = 0; ; i++) {
    const ctl = new AbortController();
    const t = setTimeout(() => ctl.abort(), timeout);
    try {
      const r = await fetch(url, { ...init, signal: ctl.signal });
      clearTimeout(t);
      if (r.status >= 500 && i + 1 < tries) continue;
      return r;
    } catch (e) {
      clearTimeout(t);
      if (i + 1 >= tries) throw new Error(navigator.onLine === false ? "pas de connexion" : "le serveur ne répond pas");
      await new Promise((ok) => setTimeout(ok, 800));
    }
  }
}

async function rest(path, from = 0, to = 999) {
  const r = await fetchRetry(`${SUPABASE_URL}/rest/v1/${path}`, {
    headers: { apikey: SUPABASE_KEY, Range: `${from}-${to}`, Prefer: "count=exact" },
  });
  if (!r.ok) throw new Error(`${r.status} ${await r.text()}`);
  const total = Number((r.headers.get("content-range") || "").split("/")[1]) || null;
  return { rows: await r.json(), total };
}

async function restAll(base) {
  const first = await rest(base, 0, 999);
  let rows = first.rows;
  const total = first.total ?? rows.length;
  const pages = [];
  for (let from = 1000; from < total; from += 1000) pages.push(rest(base, from, from + 999));
  for (const p of await Promise.all(pages)) rows = rows.concat(p.rows);
  return rows;
}

// Copie locale des données (Cache Storage) : démarrage immédiat et utilisation hors ligne.
// Elle est réutilisée tant que la synchronisation du serveur n'a pas changé.
// v2 : ajout des numéros d'apparence (cabine d'essayage 3D)
// v3 : niveaux requis officiels, noms et apparences lus en jeu
const DATA_CACHE = "wowforever-data-v4", DATA_KEY = "./__data.json";
try { caches.delete("wowforever-data-v1"); caches.delete("wowforever-data-v2"); caches.delete("wowforever-data-v3"); } catch { /* */ }
async function cachedData() {
  try { const c = await caches.open(DATA_CACHE); const r = await c.match(DATA_KEY); return r ? await r.json() : null; } catch { return null; }
}
async function storeData(d) {
  try { const c = await caches.open(DATA_CACHE); await c.put(DATA_KEY, new Response(JSON.stringify(d), { headers: { "content-type": "application/json" } })); } catch { /* stockage refusé : on recharge à chaque fois */ }
}
async function loadData() {
  let version = null, offline = false;
  // Version des données : synchro des fichiers du jeu et des ensembles, dernier nom traduit. La synchro des détails
  // tourne en continu (correctifs Blizzard) : la copie locale est de toute façon renouvelée après 24 h.
  try {
    const [s, n] = await Promise.all([rest("wf_sync?select=id,last_run_at&id=in.(sources,sets)"), rest("wf_names?select=fetched_at&order=fetched_at.desc&limit=1", 0, 0)]);
    version = [...s.rows.map((x) => x.last_run_at), n.rows[0]?.fetched_at].filter(Boolean).sort().join("|");
  } catch { offline = true; }
  const cache = await cachedData();
  const fresh = cache && Date.now() - new Date(cache.at).getTime() < 24 * 3600e3;
  let d;
  if (cache && (offline || (cache.version === version && fresh))) d = cache;
  else {
    try { d = await fetchData(); d.version = version; storeData(d); }
    catch (e) { if (!cache) throw e; d = cache; offline = true; }
  }
  applyData(d, offline);
  fillIcons(d);
}
// Images arrivées sur le serveur depuis la copie locale : on les récupère tout de suite (seulement les objets sans image).
// Les objets de ITEMS sont ceux de d.rows : la copie locale est mise à jour avec eux.
async function fillIcons(d) {
  const miss = ITEMS.filter((it) => !it.icon && !it.icon_url).map((it) => it.id);
  if (!miss.length) return;
  let n = 0;
  for (let i = 0; i < miss.length; i += 150) {
    try {
      const r = await rest(`wf_items?select=id,icon_url,appearance_id&icon_url=not.is.null&id=in.(${miss.slice(i, i + 150).join(",")})`);
      for (const x of r.rows) {
        const it = BY_ID.get(x.id);
        if (it) { it.icon_url = x.icon_url; it.appearance_id = it.appearance_id || x.appearance_id; n++; }
      }
    } catch { return; }
  }
  if (n) { storeData(d); rerender(); if (typeof gRender === "function") gRender(); }
}
async function fetchData() {
  const cols = "id,name_fr,name_en,quality,item_level,required_level,item_class,item_subclass,subclass_name,inventory_type,binding,stats,armor,weapon_dps,weapon_speed,spells,allowed_classes,avail_phase,available_from,sources,icon,set_id,effects,effect_stats,faction,allowed_races,conditions,purchase_price,appearance_id,icon_url,level_known";
  const [rows, ench, sets, sync, races, names] = await Promise.all([
    restAll(`wf_items_v?select=${cols}&avail_phase=not.is.null&order=id`),
    restAll("wf_enchants?select=effect_id,spell_id,name_fr,name_en,slot_type,extra_types,enchant_type,stats,phase,sources,icon&order=effect_id"),
    restAll("wf_sets?select=set_id,name_fr,name_en,item_ids,bonuses,source&order=set_id"),
    rest("wf_sync?select=id,last_run_at"),
    restAll("wf_races?select=id,name_fr,faction&order=id"),
    restAll("wf_names?select=kind,id,name_fr,extra&name_fr=not.is.null&order=kind,id").catch(() => []),
  ]);
  return { rows, ench, sets, sync: sync.rows, races, names, at: new Date().toISOString() };
}
function applyData({ rows, ench, sets, sync, races, names, at }, offline) {
  NAMES = new Map((names || []).map((n) => [`${n.kind}:${n.id}`, n]));
  RACES = new Map(races.map((r) => [r.id, r]));
  fillRaces();
  for (const r of rows) {
    r.name_fr = r.name_fr || r.name_en || `Objet #${r.id}`;
    gateByQuest(r);
    r.live = isLive(r);
    if (!BY_TYPE.has(r.inventory_type)) BY_TYPE.set(r.inventory_type, []);
    BY_TYPE.get(r.inventory_type).push(r);
  }
  ITEMS = rows;
  BY_ID = new Map(rows.map((r) => [r.id, r]));
  ENCHANTS = ench.map((e) => ({ ...e, name: cleanEnchantName(e.name_fr || e.name_en) }));
  for (const e of ENCHANTS) if (!ENCH_BY_EFFECT.has(e.effect_id)) ENCH_BY_EFFECT.set(e.effect_id, e);
  SETS = new Map(sets.map((s) => [s.set_id, { ...s, name: s.name_fr || s.name_en || `Ensemble #${s.set_id}`, bonuses: s.bonuses || [] }]));
  const live = rows.filter((r) => r.live).length, soon = rows.filter(isUpcoming).length;
  const withBonus = sets.filter((s) => (s.bonuses || []).length).length;
  $("#status").innerHTML = `<span><b>${live.toLocaleString("fr")}</b> objets disponibles en jeu aujourd'hui` +
    (soon ? ` · ${soon.toLocaleString("fr")} annoncés (raids du 9 déc.)` : "") +
    ` · ${ENCHANTS.filter((e) => e.phase === 1).length} enchantements · ${withBonus} ensembles</span>` +
    (offline ? `<span class="offline">Hors ligne : données du ${new Date(at).toLocaleString("fr")}</span>` : "");
  const last = sync.map((s) => s.last_run_at).filter(Boolean).sort().pop();
  $("#syncInfo").textContent = last ? `Dernière synchro : ${new Date(last).toLocaleString("fr")}.` : "";
}

// « Enchantement d'arme (Croisé) » -> « Croisé » ; « Enchant Chest - Greater Stats » -> « Greater Stats »
function cleanEnchantName(n) {
  n = String(n || "");
  const m = n.match(/\(([^)]+)\)\s*$/);
  if (/^Enchantement/i.test(n) && m) return m[1];
  const d = n.match(/^Enchantement [^-(]+ - (.+)$/i);
  if (d) return d[1];
  return n.replace(/^Enchant (2H )?(Weapon|Shield|Chest|Bracer|Boots|Gloves|Cloak|Off-Hand)? ?- ?/i, "");
}

// Ouvertures annoncées à une heure précise, le même instant dans toutes les régions : date des données
// (calendrier américain de WoWSims) → instant exact. Raids de Forever : 10 décembre 2026 à 0 h 01, heure de Paris
// (news.blizzard.com/fr-fr/article/24320506 ; en anglais « December 9 », heure américaine).
const OPEN_AT = { "2026-12-09": Date.parse("2026-12-09T23:01:00Z") };
// Date du jour pour le contenu : avant l'heure d'ouverture, pas encore ouvert ; après, ouvert quel que soit le fuseau
function contentToday() {
  let t = new Date().toISOString().slice(0, 10);
  for (const [d, at] of Object.entries(OPEN_AT)) {
    if (Date.now() < at && t >= d) t = new Date(at - 86400e3).toISOString().slice(0, 10);
    else if (Date.now() >= at && t < d) t = d;
  }
  return t;
}
const TODAY = contentToday();
// Disponible en jeu : phase 1 WoWSims et, pour le contenu annoncé, date d'ouverture atteinte.
// Quêtes qui demandent un butin de raid pas encore ouvert (tête d'Onyxia, souffle d'Onyxia) : récompenses disponibles à
// l'ouverture du raid (Repaire d'Onyxia : 10 décembre 2026, 0 h 01 heure de Paris), quand ce sont les seules sources de l'objet
const GATED_QUESTS = { 7491: "2026-12-09", 7496: "2026-12-09", 7509: "2026-12-09" };
function gateByQuest(it) {
  const src = it.sources || [];
  if (it.available_from || !src.length || !src.every((x) => x.t === "quest" && GATED_QUESTS[x.qid])) return;
  const d = src.map((x) => GATED_QUESTS[x.qid]).sort().pop();
  if (d > TODAY) it.available_from = d;
}
function isLive(it) { return it.avail_phase === 1 && (!it.available_from || it.available_from <= TODAY); }
function isUpcoming(it) { return it.avail_phase === 1 && it.available_from && it.available_from > TODAY; }
const SRC_LABEL = { drop: "Butin", quest: "Quête", vendor: "Vendu par", craft: "Artisanat", rep: "Réputation", pvp: "JcJ" };
// Noms français officiels (API Blizzard, table wf_names) ; à défaut, le nom anglais des fichiers du jeu.
// Les noms de PNJ n'existent pas en français dans l'API de Forever : ils restent tels quels.
let NAMES = new Map();
const nameFr = (kind, id, fallback) => {
  const n = id && NAMES.get(`${kind}:${id}`)?.name_fr;
  return n ? n.replace(/\s*\([A-Za-z' -]+\)$/, "") : fallback; // « Terres ingrates (Badlands) » -> « Terres ingrates »
};
const FACTION_FR = { 1: "Alliance", 2: "Horde" };
const DIFF_FR = { 1: "donjon", 2: "raid" };
function money(c) {
  if (!c) return "";
  const g = Math.floor(c / 10000), s = Math.floor((c % 10000) / 100), cu = c % 100;
  return [g && `${g} po`, s && `${s} pa`, cu && `${cu} pc`].filter(Boolean).join(" ");
}
// Une source en français : { label, what, cond[] }
function srcFr(x, it) {
  const zone = nameFr("zone", x.zid, x.z);
  const cond = [];
  if (x.t === "drop") {
    if (x.d && DIFF_FR[x.d]) cond.push(`en ${DIFF_FR[x.d]}`);
    const where = zone && zone !== x.n ? zone : null;
    return { label: "Butin", what: [x.n, where].filter(Boolean).join(" — "), name: x.n, where, cond };
  }
  if (x.t === "quest") {
    const q = x.qid && NAMES.get(`quest:${x.qid}`);
    if (q?.extra?.lvl) cond.push(`niveau ${q.extra.lvl} minimum`);
    if (x.f && FACTION_FR[x.f]) cond.push(`quête ${FACTION_FR[x.f] === "Alliance" ? "de l'Alliance" : "de la Horde"}`);
    const qn = nameFr("quest", x.qid, x.n);
    return { label: "Récompense de quête", what: [qn, zone].filter(Boolean).join(" — "), name: qn, where: zone, cond };
  }
  if (x.t === "vendor") {
    if (it?.purchase_price) cond.push(`prix : ${money(it.purchase_price)}`);
    if (x.f && FACTION_FR[x.f]) cond.push(`vendeur ${FACTION_FR[x.f] === "Alliance" ? "de l'Alliance" : "de la Horde"}`);
    return { label: "Vendu par", what: [x.n, zone].filter(Boolean).join(" — "), name: x.n, where: zone, cond, kind: "vendor" };
  }
  if (x.t === "rep") return { label: "Réputation", what: `${nameFr("faction", x.fid, x.n) || "?"}${x.l ? " : " + x.l : ""}`, cond };
  if (x.t === "craft") return { label: "Artisanat", what: x.n || "", cond, kind: "craft" };
  if (x.t === "pvp") return { label: "JcJ", what: "vendeur JcJ (honneur)", cond, kind: "pvp" };
  return { label: x.t, what: x.n || "", cond };
}
function srcKind(x) {
  if (x.t === "drop") return x.d === 2 ? "raid" : x.d === 1 ? "dungeon" : "world";
  return x.t;
}
// Lieu où aller chercher l'objet (pour regrouper les améliorations)
function placeOf(it) {
  const x = (it.sources || [])[0];
  if (!x) return { key: "?", label: "Butin du monde ou hôtel des ventes", kind: "world" };
  const k = srcKind(x), zone = nameFr("zone", x.zid, x.z);
  if (k === "craft") return { key: "craft:" + x.n, label: `Artisanat : ${x.n}`, kind: k };
  if (k === "rep") return { key: "rep:" + (x.fid || x.n), label: `Réputation : ${nameFr("faction", x.fid, x.n)}`, kind: k };
  if (k === "pvp") return { key: "pvp", label: "JcJ (honneur)", kind: k };
  const where = zone || x.n || "?";
  return { key: k + ":" + where, label: where + (k === "raid" ? " (raid)" : k === "dungeon" ? " (donjon)" : ""), kind: k };
}
const KIND_ICON = { raid: "🐉", dungeon: "🏰", quest: "❗", vendor: "💰", rep: "🤝", craft: "🔨", pvp: "⚔", world: "🌍" };
// Améliorations regroupées par lieu, triées par gain total : [{ label, kind, items: [{ it, g, k }], g }]
function placesHtml(entries, title) {
  const by = new Map();
  for (const e of entries) {
    const p = placeOf(e.it);
    if (!by.has(p.key)) by.set(p.key, { ...p, items: [], g: 0 });
    const b = by.get(p.key); b.items.push(e); b.g += Math.max(0, e.g || 0);
  }
  const list = [...by.values()].sort((a, b) => b.g - a.g || b.items.length - a.items.length);
  if (!list.length) return "";
  return `<h3>${title}</h3><div class="places">${list.map((b) => `<details class="place"><summary><span class="pi">${KIND_ICON[b.kind] || "•"}</span><span class="pl">${esc(b.label)}</span>
    <span class="pn">${b.items.length} objet${b.items.length > 1 ? "s" : ""}${b.g > 0 ? ` · <b class="up">+${fmt(b.g, 0)}</b>` : ""}</span></summary>
    ${b.items.map((e) => `<div class="pitem item-link" data-id="${e.it.id}">${iconHtml(e.it, "sm")}<span><b>${esc(CFG_LABEL[e.k] || "")}</b> : <span class="q-${esc(e.it.quality)}">${esc(e.it.name_fr)}</span><br><span class="meta">${esc(sourceLine(e.it, 1))}</span></span>${e.g ? `<span class="up">+${fmt(e.g, 1)}</span>` : ""}</div>`).join("")}
  </details>`).join("")}</div>`;
}
function sourceLine(it, max = 2) {
  const src = (it.sources || []).slice(0, max).map((x) => {
    const s = srcFr(x, it);
    return `${s.label}${s.what ? " : " + s.what : ""}${s.cond.length ? " (" + s.cond.join(", ") + ")" : ""}`;
  });
  return [...new Set(src)].join(" — ") || (it.avail_phase ? "Source non répertoriée (butin du monde ?)" : "");
}
// Bloc « Comment l'obtenir » : chaque source avec ses conditions, puis les conditions de la fiche officielle
// Compléments chargés à la demande dans les fiches : composants des recettes officielles, coût chez le marchand et
// grade JcJ requis (lus en jeu par l'addon des membres)
const RECIPES = new Map(), VENDOR = new Map();
function costText(v) {
  if (!v) return "";
  const [price, costs] = String(v).split("~");
  const parts = (costs || "").split("/").filter(Boolean).map((c) => { const [q, ...n] = c.split(":"); return `${Number(q).toLocaleString("fr")} ${n.join(":")}`; });
  if (Number(price) > 0) parts.unshift(money(Number(price)));
  return parts.join(" + ");
}
async function fillExtras(root) {
  for (const el of root.querySelectorAll("[data-extra]:not([data-done])")) {
    el.dataset.done = "1";
    const it = BY_ID.get(Number(el.dataset.item));
    if (!it) continue;
    const box = document.createElement("div");
    box.className = "obtain-more";
    el.appendChild(box);
    try {
      if (el.dataset.extra === "craft") {
        if (!RECIPES.has(it.id)) {
          let r = await rest(`wf_recipes?select=name_fr,profession,category,crafted_qty,reagents&crafted_item=eq.${it.id}&limit=1`);
          if (!r.rows.length && it.name_fr) r = await rest(`wf_recipes?select=name_fr,profession,category,crafted_qty,reagents&name_fr=eq.${encodeURIComponent(it.name_fr)}&limit=1`);
          RECIPES.set(it.id, r.rows[0] || null);
        }
        const rc = RECIPES.get(it.id);
        box.innerHTML = rc ? `<div class="reag-h">Composants${rc.crafted_qty > 1 ? ` (pour ${rc.crafted_qty})` : ""}</div><ul class="reag">${(rc.reagents || []).map((g) => `<li><b>${g.q}×</b> ${esc(g.n || "#" + g.id)}</li>`).join("")}</ul>${rc.category ? `<div class="meta">${esc(rc.profession)} · ${esc(rc.category)}</div>` : ""}`
          : `<div class="meta">Composants : recette absente de l'API officielle (objet propre à Forever).</div>`;
      } else {
        if (!VENDOR.has(it.id)) { const r = await rest(`wf_vendor_info?select=vendor_cost,rank_req&id=eq.${it.id}`); VENDOR.set(it.id, r.rows[0] || null); }
        const v = VENDOR.get(it.id), c = costText(v?.vendor_cost);
        if (el.dataset.extra === "pvp") box.innerHTML = (v?.rank_req ? `<div>🎖 <b>${esc(v.rank_req)}</b></div>` : "") + (c ? `<div>💰 Coût : <b>${esc(c)}</b></div>` : "")
          || `<div class="meta">Grade et coût en honneur : ajoutés dès qu'un membre équipé de l'addon ouvre le vendeur JcJ.</div>`;
        else if (c && !/^\d+ po( \d+ pa)?( \d+ pc)?$/.test(c)) box.innerHTML = `<div>💰 Coût : <b>${esc(c)}</b></div>`;
      }
    } catch { box.remove(); }
  }
}

function obtainHtml(it) {
  const src = (it.sources || []).map((x) => srcFr(x, it));
  const cond = [...(it.conditions || [])];
  if (it.allowed_classes?.length && CLASS_NAMES_FR) cond.push(`Classes : ${it.allowed_classes.map((c) => CLASS_NAMES_FR[c] || c).join(", ")}`);
  // Faction déduite des sources connues (quêtes, vendeurs) : les données peuvent ne pas avoir la quête de l'autre faction
  const derived = (it.sources || []).some((x) => x.t === "quest" || x.t === "vendor" || x.t === "rep");
  if (it.faction && FACTION_FR[it.faction]) cond.push(derived ? `Sources connues : ${FACTION_FR[it.faction]} uniquement` : `Réservé ${it.faction === 1 ? "à l'Alliance" : "à la Horde"}`);
  if (isUpcoming(it)) cond.push(`Disponible à partir du ${fmtDate(it.available_from)}`);
  if (!src.length && !cond.length) return `<div class="obtain"><div class="obtain-h">Comment l'obtenir</div><div class="meta">Source non répertoriée : probablement un butin du monde (monstres de la zone de son niveau) ou l'hôtel des ventes.</div></div>`;
  return `<div class="obtain"><div class="obtain-h">Comment l'obtenir</div>
    ${src.map((s) => `<div class="obtain-src"${s.kind ? ` data-extra="${s.kind}" data-item="${it.id}"` : ""}><b>${esc(s.label)}</b>${s.name != null ? `${s.name ? `<div class="obtain-name">${esc(s.name)}</div>` : ""}${s.where ? `<div class="obtain-where">📍 ${esc(s.where)}</div>` : ""}` : s.what ? " : " + esc(s.what) : ""}${s.cond.length ? `<div class="meta">${esc(s.cond.join(" · "))}</div>` : ""}</div>`).join("")}
    ${cond.length ? `<div class="obtain-cond">${cond.map((c) => `<div>⚠ ${esc(c)}</div>`).join("")}</div>` : ""}
  </div>`;
}
const CLASS_NAMES_FR = { 1: "Guerrier", 2: "Paladin", 3: "Chasseur", 4: "Voleur", 5: "Prêtre", 7: "Chaman", 8: "Mage", 9: "Démoniste", 11: "Druide" };
// Date affichée : jour d'ouverture à Paris pour une ouverture à heure précise (« 10 décembre »), sinon la date des données
function fmtDate(d) {
  if (OPEN_AT[d]) return new Date(OPEN_AT[d]).toLocaleDateString("fr", { day: "numeric", month: "long", timeZone: "Europe/Paris" });
  return new Date(d + "T12:00:00").toLocaleDateString("fr", { day: "numeric", month: "long" });
}

function profile() { return PROFILES[$("#profile").value] || PROFILES.GENERIC; }
function profileClass() { return profile().cls; }
function useEffects() { return $("#useEffects")?.checked !== false; }

// Traits raciaux de Forever qui changent la valeur des objets (fichiers du jeu, via WoWSims) :
// Humain = Esprit ×1,1 ; Nain = +1 % de toucher (plafond atteint plus tôt) ; Elfe de la nuit = +1 % d'esquive.
const RACE_NOTES = {
  1: "Humain : +1 % de critique et Esprit ×1,1 (l'Esprit des objets vaut 10 % de plus).",
  3: "Nain : +1 % de toucher — le plafond de toucher est atteint 10 points plus tôt.",
  4: "Elfe de la nuit : +1 % d'esquive.",
};
function raceId() { return Number($("#race")?.value) || 0; }
function raceFaction() { return RACES.get(raceId())?.faction ?? null; }

function weightsFor(profKey) {
  const p = PROFILES[profKey];
  const w = { ...p.w };
  if (raceId() === 1 && w.SPI) w.SPI *= 1.1;
  if (p.cls === "DRUID" && w.AP && w.FAP === undefined) w.FAP = w.AP; // PA farouche = PA en forme de chat/ours
  return w;
}

function normStats(stats) {
  const st = { ...(stats || {}) };
  // Les fichiers du jeu inscrivent la puissance d'attaque en mêlée ET à distance : ne la compter qu'une fois.
  if (st.ATTACK_POWER && st.ATTACK_POWER === st.RANGED_ATTACK_POWER) delete st.RANGED_ATTACK_POWER;
  return st;
}

function scoreStats(stats, profKey) {
  const w = weightsFor(profKey), schools = SCHOOLS[profKey] || [];
  let s = 0;
  for (const [k, v] of Object.entries(normStats(stats))) {
    let key = STAT_MAP[k];
    const m = k.match(/^BONUS_STAT_(\w+)_DAMAGE_DONE$/);
    if (!key && m) key = schools.includes(m[1]) ? "SPDMG" : null;
    let wt = key ? (w[key] || 0) : 0;
    if (!wt) continue;
    if (RATING_PER_PCT[key]) wt /= RATING_PER_PCT[key];
    s += wt * v;
  }
  return s;
}

const SCORE_CACHE = new Map();
function scoreItem(item, profKey, slotId) {
  const eff = useEffects();
  const ck = `${profKey}|${raceId()}|${item.id}|${slotId === 17 ? 17 : 0}|${eff ? 1 : 0}`;
  if (SCORE_CACHE.has(ck)) return SCORE_CACHE.get(ck);
  const p = PROFILES[profKey];
  // Arme de jet chez le chasseur : ne sert pas à ses tirs, elle compte pour 0 (même règle que l'addon)
  if (item.inventory_type === "THROWN" && String(profKey).startsWith("HUNTER")) { SCORE_CACHE.set(ck, 0); return 0; }
  let s = scoreStats(item.stats, profKey);
  if (eff && item.effect_stats) s += scoreStats(item.effect_stats, profKey);
  if (item.weapon_dps && p.w.DPS) {
    const ranged = ["RANGED", "RANGEDRIGHT", "THROWN"].includes(item.inventory_type);
    let w = p.w.DPS * ((p.dps === "ranged") === ranged ? 1 : 0.1);
    if (slotId === 17) w *= 0.5;
    s += w * Number(item.weapon_dps);
  }
  SCORE_CACHE.set(ck, s);
  return s;
}

// ---------- Ensembles ----------
function setBonusScore(setId, count, profKey) {
  const set = SETS.get(setId);
  if (!set || count < 2) return 0;
  let s = 0;
  for (const b of set.bonuses) if (b.c <= count) s += scoreStats(b.s, profKey);
  return s;
}
function setActiveBonuses(setId, count) {
  const set = SETS.get(setId);
  return set ? set.bonuses.filter((b) => b.c <= count) : [];
}

// Faction et race : objets réservés (restriction ou sources d'une seule faction) et races autorisées par l'API officielle
function factionRaceOk(item) {
  const rid = raceId(), fac = raceFaction();
  if (fac && item.faction && item.faction !== fac) return false;
  if (rid && item.allowed_races?.length && !item.allowed_races.includes(rid)) return false;
  return true;
}

function canUse(item, cls) {
  if (!factionRaceOk(item)) return false;
  if (!cls) return true;
  if (item.allowed_classes?.length && !item.allowed_classes.includes(CLASS_IDS[cls])) return false;
  if (item.item_class === 4) return (ARMOR_OK[cls] || []).includes(item.item_subclass);
  if (item.item_class === 2) return (WEAPON_OK[cls] || []).includes(item.item_subclass);
  return true;
}

function fitsSlot(item, slot, cls, lvl) {
  if (!slot.types.includes(item.inventory_type)) return false;
  // Arme en main gauche (« une main » ou « main gauche ») : seulement avec l'ambidextrie
  if (slot.id === 17 && (item.inventory_type === "WEAPON" || item.inventory_type === "WEAPONOFFHAND") && !canDW(cls, lvl)) return false;
  if (slot.id === 18 && item.inventory_type === "RELIC") {
    const relic = { PALADIN: 7, DRUID: 8, SHAMAN: 9 }[cls];
    return !cls || item.item_subclass === relic;
  }
  return true;
}

// ---------- Enchantements ----------
function enchantFits(e, slotId, item) {
  const types = [e.slot_type, ...(e.extra_types || [])];
  const ok = types.some((t) => (ENCH_SLOT[t] || []).includes(slotId === 161 ? 16 : slotId));
  if (!ok) return false;
  if (e.slot_type !== 13) return true;
  const inv = item?.inventory_type;
  // 0 normal (toute arme), 1 deux mains, 2 bouclier, 4 bâton, 5 main gauche tenue
  if (e.enchant_type === 2) return inv === "SHIELD";
  if (e.enchant_type === 5) return inv === "HOLDABLE";
  if (inv === "SHIELD" || inv === "HOLDABLE") return false;
  if (e.enchant_type === 1) return !item || inv === "TWOHWEAPON";
  if (e.enchant_type === 4) return !item || (inv === "TWOHWEAPON" && item.item_subclass === 10);
  return slotId !== 17 || inv?.startsWith("WEAPON");
}

function bestEnchant(slotId, profKey, item) {
  let best = null;
  for (const e of ENCHANTS) {
    if (e.phase !== 1 || !enchantFits(e, slotId, item)) continue;
    const s = scoreStats(e.stats, profKey);
    if (s > 0 && (!best || s > best.s)) best = { e, s };
  }
  return best;
}

function procEnchants(slotId, profKey, item) {
  const p = PROFILES[profKey];
  if (!["melee", "tank"].includes(p.kind) || ![16, 161, 17].includes(slotId)) return [];
  return PROC_ENCHANTS.map((id) => ENCH_BY_EFFECT.get(id))
    .filter((e) => e && e.phase === 1 && enchantFits(e, slotId, item));
}

function enchantStatLine(e) {
  return Object.entries(normStats(e.stats)).map(([k, v]) => `+${v} ${STAT_FR[k] || k.toLowerCase()}`).join(", ");
}

function enchantHtml(slotId, profKey, item) {
  const b = bestEnchant(slotId, profKey, item);
  const procs = procEnchants(slotId, profKey, item);
  if (!b && !procs.length) return "";
  const main = b ? `<b>${esc(b.e.name)}</b> <span class="meta">(${esc(enchantStatLine(b.e))})</span>` : "";
  const alt = procs.length ? `<div class="meta">À effet, non chiffré : ${procs.map((e) => esc(e.name)).join(", ")}</div>` : "";
  return `<div class="ench">✦ Enchantement conseillé : ${main || "—"}${alt}</div>`;
}

// ---------- Affichage ----------
const SUBCLASS_FR = {
  "4:0": "Divers", "4:1": "Tissu", "4:2": "Cuir", "4:3": "Mailles", "4:4": "Plaques", "4:6": "Bouclier",
  "4:7": "Libram", "4:8": "Idole", "4:9": "Totem", "2:0": "Hache", "2:1": "Hache à deux mains", "2:2": "Arc",
  "2:3": "Arme à feu", "2:4": "Masse", "2:5": "Masse à deux mains", "2:6": "Arme d'hast", "2:7": "Épée",
  "2:8": "Épée à deux mains", "2:10": "Bâton", "2:13": "Arme de pugilat", "2:15": "Dague", "2:16": "Armes de jet",
  "2:18": "Arbalète", "2:19": "Baguette",
};
function subclassName(it) { return it.subclass_name || SUBCLASS_FR[`${it.item_class}:${it.item_subclass}`] || ""; }

function statText(stats) {
  return Object.entries(normStats(stats)).map(([k, v]) => `+${fmt(v, Number.isInteger(v) ? 0 : 1)} ${STAT_FR[k] || k.toLowerCase().replace(/_/g, " ")}`).join(", ");
}
function statLine(item) {
  const parts = Object.entries(normStats(item.stats)).map(([k, v]) => `+${v} ${STAT_FR[k] || k.toLowerCase().replace(/_/g, " ")}`);
  if (item.armor) parts.unshift(`${item.armor} armure`);
  if (item.weapon_dps) parts.unshift(`${fmt(item.weapon_dps)} DPS (${fmt(item.weapon_speed, 2)})`);
  return parts.join(" · ");
}

function effectsHtml(item) {
  const effs = (item.effects || []).filter((e) => e.k !== "equip" || Object.keys(e.s || {}).length);
  if (!effs.length && !(item.spells || []).length) return "";
  const lines = effs.map((e) => {
    const kind = e.k === "use" ? "Utiliser" : e.k === "proc" ? "Chance" : "Équipé";
    const stats = Object.keys(e.s || {}).length ? ` : ${esc(statText(e.s))}${e.d ? ` pendant ${e.d} s` : ""}${e.cd ? `, recharge ${e.cd >= 60 ? fmt(e.cd / 60, 0) + " min" : e.cd + " s"}` : ""}${e.ppm ? `, ~${fmt(e.ppm, 1)}/min` : ""}` : "";
    const avg = e.up != null && Object.keys(e.s || {}).length ? ` <span class="up">≈ ${esc(statText(Object.fromEntries(Object.entries(e.s).map(([k, v]) => [k, Math.round(v * e.up * 10) / 10]))))} en moyenne</span>` : "";
    return `<div>${kind} — ${esc(e.n)}${stats}${avg}</div>`;
  });
  // texte officiel FR (API) quand il existe
  for (const sp of item.spells || []) lines.push(`<div class="fr">${esc(sp)}</div>`);
  return `<div class="spells">${lines.join("")}</div>`;
}

function setHtml(item, wornCount) {
  if (!item.set_id) return "";
  const set = SETS.get(item.set_id);
  if (!set) return "";
  const n = set.item_ids?.length || 0;
  const bonus = set.bonuses.map((b) => {
    const on = wornCount != null && b.c <= wornCount;
    const val = Object.keys(b.s || {}).length ? (b.src === "jeu" ? ` <span class="tt-chk" title="Valeur lue dans les fichiers du jeu">✓</span>` : "") : " <i>(effet non chiffré)</i>";
    return `<li class="${on ? "on" : ""}">${esc(b.t || `(${b.c}) ${statText(b.s)}`).replace(/\n/g, "<br>")}${val}</li>`;
  }).join("");
  return `<details class="set"><summary>⬡ ${esc(set.name)}${wornCount != null ? ` · ${wornCount}/${n} portés` : ` · ${n} pièces`}</summary>${bonus ? `<ul>${bonus}</ul>` : `<div class="meta">Bonus non publiés par l'API officielle.</div>`}</details>`;
}

// Image : icône des fichiers du jeu, sinon image officielle de l'API ; en cas d'échec, l'autre, puis un cadre vide
function iconHtml(item, size = "") {
  const q = esc(item?.quality || "COMMON");
  const a = item?.icon ? ICON(item.icon) : "", b = item?.icon_url || "";
  const src = a || b, alt = a && b && a !== b ? b : "";
  return src
    ? `<img class="ico ${size} b-${q}" src="${esc(src)}"${alt ? ` data-alt="${esc(alt)}"` : ""} alt="" loading="lazy" decoding="async" onerror="icoErr(this)">`
    : `<span class="ico ${size} b-${q} ph"></span>`;
}
function icoErr(img) {
  const alt = img.dataset.alt;
  if (alt) { img.removeAttribute("data-alt"); img.src = alt; return; }
  img.onerror = null;
  img.removeAttribute("src");
  img.classList.add("ph");
}

// Objet proposé : même présentation que l'objet porté (fiche du jeu), avec le gain en tête et où l'obtenir
function propHtml(item, score, opts = {}) {
  const g = opts.gain;
  const badge = isUpcoming(item) ? `<span class="badge soon">dès le ${esc(fmtDate(item.available_from))}</span>` : !item.live ? `<span class="badge off">pas encore en jeu</span>` : "";
  const src = sourceLine(item, 1);
  return `<div class="item prop" data-id="${item.id}">
    <div class="prop-h">${g != null ? `<span class="prop-gain ${g >= 0 ? "up" : "down"}">${g >= 0 ? "+" : ""}${fmt(g)}${opts.pct != null ? ` <small>(${opts.pct >= 0 ? "+" : ""}${fmt(opts.pct, 0)} %)</small>` : ""}</span>` : "<span></span>"}<span class="meta">score ${fmt(score)} ${badge}</span></div>
    ${tooltipHtml(item, { worn: 0, compact: true })}
    ${src ? `<div class="prop-src">📍 ${esc(src)}</div>` : ""}
    ${opts.note ? `<div class="note">${opts.note}</div>` : ""}
  </div>`;
}
function itemHtml(item, score, opts = {}) {
  const badge = isUpcoming(item) ? `<span class="badge soon">dès le ${esc(fmtDate(item.available_from))}</span>`
    : !item.live ? `<span class="badge off">pas encore en jeu</span>` : "";
  const tag = opts.tag ? `<span class="badge tag">${esc(opts.tag)}</span>` : "";
  const src = sourceLine(item);
  const gain = opts.gain != null ? `<div class="gain ${opts.gain >= 0 ? "up" : "down"}">${opts.gain >= 0 ? "+" : ""}${fmt(opts.gain)}${opts.pct != null ? ` <small>(${opts.pct >= 0 ? "+" : ""}${fmt(opts.pct, 0)} %)</small>` : ""}</div>` : "";
  return `<div class="item" data-id="${item.id}">
    ${iconHtml(item)}
    <div class="body">
      <div class="name q-${esc(item.quality)}">${esc(item.name_fr)} ${badge}${tag}</div>
      <div class="meta">iLvl <b>${item.item_level ?? "?"}</b> · niv. ${item.required_level || 1} · ${esc(subclassName(item))}${item.binding === "ON_ACQUIRE" ? " · lié quand ramassé" : ""}</div>
      <div class="stats">${esc(statLine(item)) || "Aucune stat"}</div>
      ${effectsHtml(item)}${setHtml(item, opts.worn)}
      ${src ? `<div class="src">${esc(src)}</div>` : ""}
      ${opts.note ? `<div class="note">${opts.note}</div>` : ""}
    </div>
    <div class="score">${fmt(score)}${gain}</div>
  </div>`;
}

function candidates(slot, opts) {
  const cls = opts.cls ?? profileClass(), lvl = opts.lvl ?? (Number($("#maxlvl").value) || 60), key = opts.key ?? $("#profile").value;
  const pool = slot.types.flatMap((t) => BY_TYPE.get(t) || []);
  return pool.filter((it) => fitsSlot(it, slot, cls, lvl) && (it.required_level ?? 0) <= lvl
      && (!opts.live || it.live) && (!opts.usable || canUse(it, cls))
      && (QUALITY_RANK[it.quality] ?? 0) >= (opts.minQ ?? 0)
      && (!opts.hideBop || it.binding !== "ON_ACQUIRE"))
    .map((it) => ({ it, s: scoreItem(it, key, slot.id) }))
    .filter((x) => x.s > 0)
    .sort((a, b) => b.s - a.s);
}

// ---------- Optimiseur global (combinaisons + bonus de set) ----------
// Emplacements de la configuration : clé -> définition de recherche
const CFG = [
  ["head", 0, 1], ["neck", 1, 2], ["shoulder", 2, 3], ["back", 3, 15], ["chest", 4, 5], ["wrist", 5, 9],
  ["hands", 6, 10], ["waist", 7, 6], ["legs", 8, 7], ["feet", 9, 8], ["ring1", 10, 11], ["ring2", 10, 12],
  ["trinket1", 11, 13], ["trinket2", 11, 14], ["mh", null, 16], ["oh", 14, 17], ["ranged", 15, 18],
];
const CFG_LABEL = { head: "Tête", neck: "Cou", shoulder: "Épaules", back: "Dos", chest: "Torse", wrist: "Poignets", hands: "Mains", waist: "Taille", legs: "Jambes", feet: "Pieds", ring1: "Doigt 1", ring2: "Doigt 2", trinket1: "Bijou 1", trinket2: "Bijou 2", mh: "Main droite", oh: "Main gauche", ranged: "Distance" };
const EXPORT_TO_CFG = { 1: "head", 2: "neck", 3: "shoulder", 15: "back", 5: "chest", 9: "wrist", 10: "hands", 6: "waist", 7: "legs", 8: "feet", 11: "ring1", 12: "ring2", 13: "trinket1", 14: "trinket2", 16: "mh", 17: "oh", 18: "ranged" };
const CFG_TO_EXPORT = Object.fromEntries(Object.entries(EXPORT_TO_CFG).map(([a, b]) => [b, Number(a)]));
const MH_SLOT = { id: 16, name: "Main droite", types: ["WEAPON", "WEAPONMAINHAND", "TWOHWEAPON"] };

// Style d'armes de la spé (profil « weapons ») : les coefficients de WoWSims sont simulés avec ce style.
// 2h = arme à deux mains, dw = deux armes à une main, shield = arme à une main + bouclier ; sans style : meilleure combinaison.
// Avant l'ambidextrie (guerrier niveau 20), une spé « deux armes » prend la meilleure combinaison disponible
function weaponStyle(key) {
  const st = PROFILES[key]?.weapons || null;
  return st === "dw" && !canDW(PROFILES[key].cls) ? null : st;
}
function weaponStyleOk(it, k, key) {
  const st = weaponStyle(key);
  if (!st || (k !== "mh" && k !== "oh")) return true;
  const t = it.inventory_type;
  if (st === "2h") return k === "mh" && t === "TWOHWEAPON";
  if (st === "dw") return k === "mh" ? t !== "TWOHWEAPON" : t === "WEAPON" || t === "WEAPONOFFHAND";
  if (st === "shield") return k === "mh" ? t !== "TWOHWEAPON" : t === "SHIELD";
  return true;
}
const WEAPON_STYLE_FR = { "2h": "arme à deux mains", dw: "deux armes à une main", shield: "arme à une main et bouclier" };

function cfgCandidates(opts) {
  const out = {};
  for (const [key, si, slotId] of CFG) {
    const slot = si === null ? MH_SLOT : SLOTS[si];
    const pk = opts.key ?? $("#profile").value;
    const list = candidates(slot, opts).filter((x) => weaponStyleOk(x.it, key, pk));
    const top = list.slice(0, 12);
    // + les pièces de set disponibles pour cet emplacement (même moins bonnes seules)
    const seen = new Set(top.map((x) => x.it.id));
    for (const x of list) if (x.it.set_id && SETS.get(x.it.set_id)?.bonuses.some((b) => Object.keys(b.s || {}).length) && !seen.has(x.it.id)) { top.push(x); seen.add(x.it.id); }
    out[key] = top.map((x) => x.it);
  }
  return out;
}

function cfgScore(cfg, profKey) {
  let s = 0;
  const counts = new Map(), seen = new Set();
  const twoHand = cfg.mh?.inventory_type === "TWOHWEAPON";
  for (const [key, , slotId] of CFG) {
    const it = cfg[key];
    if (!it || (key === "oh" && twoHand)) continue;
    s += scoreItem(it, profKey, slotId);
    if (it.set_id && !seen.has(it.id)) { seen.add(it.id); counts.set(it.set_id, (counts.get(it.set_id) || 0) + 1); }
  }
  for (const [sid, c] of counts) s += setBonusScore(sid, c, profKey);
  // Toucher au-delà du plafond : ne sert à rien, on le retire du score (comme l'addon)
  const p = PROFILES[profKey], w = p && p.hit ? weightsFor(profKey).HIT || 0 : 0;
  if (w > 0) {
    const over = cfgTotals(cfg, counts).HIT - ((HIT_CAPS[p.hit] ?? 99) - baseHit(profKey));
    if (over > 0) s -= w * over;
  }
  return { score: s, counts };
}
// Pourcentages apportés par l'équipement (objets, effets comptés, bonus d'ensemble actifs) : toucher, critique, hâte, expertise
function statPcts(stats, out) {
  for (const [k, v] of Object.entries(normStats(stats))) {
    const key = STAT_MAP[k];
    if (key && RATING_PER_PCT[key]) out[key] = (out[key] || 0) + v / RATING_PER_PCT[key];
  }
  return out;
}
function cfgTotals(cfg, counts) {
  const out = { HIT: 0, CRIT: 0, HASTE: 0, EXP: 0 };
  const twoHand = cfg.mh?.inventory_type === "TWOHWEAPON";
  const eff = useEffects();
  for (const [key] of CFG) {
    const it = cfg[key];
    if (!it || (key === "oh" && twoHand)) continue;
    statPcts(it.stats, out);
    if (eff && it.effect_stats) statPcts(it.effect_stats, out);
  }
  for (const [sid, c] of counts || []) for (const b of setActiveBonuses(sid, c)) statPcts(b.s, out);
  return out;
}
// Bloc « Plafonds » : toucher par rapport au plafond de la spé, et les autres pourcentages de l'équipement
function capsHtml(cfg, profKey) {
  const p = PROFILES[profKey];
  if (!p) return "";
  const t = cfgTotals(cfg, cfgScore(cfg, profKey).counts);
  const rows = [];
  const cap = p.hit ? HIT_CAPS[p.hit] : null;
  let hitNote = "";
  if (cap) {
    const bh = baseHitInfo(profKey);
    const h = t.HIT + bh.v, pct = Math.min(100, (h / cap) * 100);
    const kind = { melee: "mêlée", ranged: "distance", spell: "sorts" }[p.hit];
    const state = h > cap + 0.05 ? `<span class="warnc">+${fmt(h - cap, 1)} % au-delà, perdus</span>` : h >= cap - 0.05 ? `<span class="up">✓ atteint</span>`
      : `<span class="down">il manque ${fmt(cap - h, 1)} % (${Math.ceil((cap - h) * RATING_PER_PCT.HIT)} de score de toucher)</span>`;
    const parts = `Équipement ${fmt(t.HIT, 1)} %${bh.v ? ` + ${bh.src === "race" ? "race" : "talents et race"} ${fmt(bh.v, 1)} %` : ""}`;
    // Sous le plafond : l'échange le moins coûteux qui l'atteint, avec ce qu'il coûte au score
    let fill = "";
    if (h < cap - 0.05) {
      const cls = p.cls, lvl = Number($("#maxlvl").value) || 60;
      const cands = cfgCandidates({ key: profKey, cls, lvl, usable: true, minQ: 0, live: true });
      const base = cfgScore(cfg, profKey).score;
      let bestFill = null;
      for (const [k] of CFG) for (const x of cands[k] || []) {
        if (cfg[k]?.id === x.id || Object.values(cfg).some((c) => c?.id === x.id)) continue;
        const tt = { ...cfg, [k]: x };
        if (k === "mh" && x.inventory_type === "TWOHWEAPON") tt.oh = null;
        if (!validCfg(tt)) continue;
        const sc = cfgScore(tt, profKey);
        if (cfgTotals(tt, sc.counts).HIT + bh.v < cap - 0.05) continue;
        const loss = base - sc.score;
        if (!bestFill || loss < bestFill.loss) bestFill = { k, x, loss };
      }
      if (bestFill) fill = `<div class="meta">Pour l'atteindre : ${esc(CFG_LABEL[bestFill.k])} → <span class="item-link q-${esc(bestFill.x.quality)}" data-id="${bestFill.x.id}">${esc(bestFill.x.name_fr)}</span> (${bestFill.loss > 0 ? `−${fmt(bestFill.loss, 1)} de score : le plan optimal juge que ce toucher ne vaut pas ce qu'on perd ailleurs` : `+${fmt(-bestFill.loss, 1)} de score`}).</div>`;
      else fill = `<div class="meta">Aucun échange d'un seul objet ne l'atteint avec ce qui est disponible.</div>`;
    }
    rows.push(`<div class="cap"><div class="cap-h"><b>Toucher (${kind})</b><span>${fmt(h, 1)} % / ${cap} %</span></div><div class="g-bar"><i style="width:${pct}%"></i></div><div class="meta">${parts} · ${state}</div>${fill}</div>`);
    hitNote = bh.src === "char" ? "Talents et race lus sur ton personnage dans le jeu (export de l'addon)." : bh.src === "race" ? "Race comptée ; importe ton personnage (onglet Perso) pour compter aussi tes talents." : "Importe ton personnage (onglet Perso) pour compter tes talents et ta race.";
  }
  const info = [["CRIT", "Critique"], ["HASTE", "Hâte"], ["EXP", "Expertise"]].filter(([k]) => t[k] > 0.05 && (PROFILES[profKey].w[k] || 0) > 0);
  if (info.length) rows.push(`<div class="cap-other">${info.map(([k, n]) => `<div class="cap-h"><b>${n}</b><span>${fmt(t[k], 1)} %</span></div>`).join("")}<div class="meta">Pas de plafond contre un boss : chaque % compte, l'optimiseur en prend autant que possible.</div></div>`);
  if (!rows.length) return "";
  const est = p.hitEstimated ? " Valeur du toucher estimée (1 % de toucher = 1 % de critique) : la simulation le donne nul car son équipement de test était déjà au plafond." : "";
  return `<div class="caps"><h3>🎯 Plafonds</h3>${rows.join("")}<p class="meta">Le toucher compte jusqu'au plafond, plus au-delà. ${hitNote}${est}</p></div>`;
}

function validCfg(cfg) {
  if (cfg.ring1 && cfg.ring2 && cfg.ring1.id === cfg.ring2.id) return false;
  if (cfg.trinket1 && cfg.trinket2 && cfg.trinket1.id === cfg.trinket2.id) return false;
  if (cfg.mh && cfg.oh && cfg.mh.id === cfg.oh.id) return false;
  return true;
}

function optimize(opts, start = {}) {
  const key = opts.key;
  const cands = cfgCandidates(opts);
  const cfg = { ...start };
  // départ : meilleur objet seul par emplacement (si l'emplacement est vide)
  // Armes portées hors du style de la spé (ex. deux armes pour Armes) : on part du bon style
  const st = weaponStyle(key);
  if (st === "2h" && cfg.mh?.inventory_type !== "TWOHWEAPON" && cands.mh[0]) { cfg.mh = cands.mh[0]; cfg.oh = null; }
  if ((st === "dw" || st === "shield") && (cfg.mh?.inventory_type === "TWOHWEAPON" || (cfg.oh && !weaponStyleOk(cfg.oh, "oh", key)))) {
    if (cfg.mh?.inventory_type === "TWOHWEAPON") cfg.mh = cands.mh[0] || null;
    cfg.oh = cands.oh.find((it) => it.id !== cfg.mh?.id) || null;
  }
  for (const [k] of CFG) if (!cfg[k] && !(k === "oh" && cfg.mh?.inventory_type === "TWOHWEAPON")) cfg[k] = cands[k].find((it) => { const t = { ...cfg, [k]: it }; return validCfg(t); }) || null;
  let cur = cfgScore(cfg, key).score;
  for (let iter = 0; iter < 30; iter++) {
    let best = null;
    // 1) échanges simples
    for (const [k] of CFG) {
      for (const it of cands[k]) {
        if (cfg[k]?.id === it.id) continue;
        const t = { ...cfg, [k]: it };
        if (k === "mh" && it.inventory_type === "TWOHWEAPON") t.oh = null;
        if (k === "oh" && cfg.mh?.inventory_type === "TWOHWEAPON") continue;
        if (!validCfg(t)) continue;
        const sc = cfgScore(t, key).score;
        if (sc > cur + 0.01 && (!best || sc > best.sc)) best = { t, sc };
      }
    }
    // 2) armes : main droite + main gauche ensemble (sortir d'une arme à deux mains)
    for (const m of cands.mh.filter((x) => x.inventory_type !== "TWOHWEAPON").slice(0, 6)) {
      for (const o of cands.oh.slice(0, 6)) {
        const t = { ...cfg, mh: m, oh: o };
        if (!validCfg(t)) continue;
        const sc = cfgScore(t, key).score;
        if (sc > cur + 0.01 && (!best || sc > best.sc)) best = { t, sc };
      }
    }
    // 3) « paquets » de set : poser 2, 3, 4… pièces d'un même ensemble d'un coup
    const bySet = new Map();
    for (const [k] of CFG) for (const it of cands[k]) if (it.set_id) {
      if (!bySet.has(it.set_id)) bySet.set(it.set_id, []);
      bySet.get(it.set_id).push([k, it]);
    }
    for (const [, pieces] of bySet) {
      if (pieces.length < 2) continue;
      // meilleure pièce par emplacement, triées par perte la plus faible
      const perSlot = new Map();
      for (const [k, it] of pieces) {
        const d = scoreItem(it, key, CFG.find((c) => c[0] === k)[2]) - (cfg[k] ? scoreItem(cfg[k], key, CFG.find((c) => c[0] === k)[2]) : 0);
        if (!perSlot.has(k) || d > perSlot.get(k).d) perSlot.set(k, { it, d });
      }
      const order = [...perSlot.entries()].sort((a, b) => b[1].d - a[1].d);
      const t = { ...cfg };
      for (let n = 0; n < order.length; n++) {
        const [k, { it }] = order[n];
        t[k] = it;
        if (k === "mh" && it.inventory_type === "TWOHWEAPON") t.oh = null;
        if (n < 1 || !validCfg(t)) continue;
        const sc = cfgScore(t, key).score;
        if (sc > cur + 0.01 && (!best || sc > best.sc)) best = { t: { ...t }, sc };
      }
    }
    if (!best) break;
    Object.assign(cfg, best.t);
    if (best.t.oh === null) cfg.oh = null;
    cur = best.sc;
  }
  return { cfg, ...cfgScore(cfg, key) };
}

function setsSummaryHtml(counts, profKey) {
  const lines = [];
  for (const [sid, c] of counts) {
    const set = SETS.get(sid);
    if (!set || c < 2) continue;
    const act = setActiveBonuses(sid, c);
    if (!act.length) continue;
    const val = setBonusScore(sid, c, profKey);
    lines.push(`<li><b>${esc(set.name)}</b> (${c}/${set.item_ids?.length || "?"})${val ? ` <span class="up">+${fmt(val)}</span>` : ""}<div class="meta">${act.map((b) => esc(b.t || `(${b.c}) ${statText(b.s)}`).replace(/\n/g, "<br>")).join("<br>")}</div></li>`);
  }
  return lines.length ? `<h3>Bonus d'ensemble actifs</h3><ul class="setsum">${lines.join("")}</ul>` : "";
}


// ---------- Présentation façon armurerie officielle ----------
// Disposition de l'armurerie : 8 emplacements à gauche, 8 à droite, les armes en bas.
const DOLL_LEFT = ["head", "neck", "shoulder", "back", "chest", "shirt", "tabard", "wrist"];
const DOLL_RIGHT = ["hands", "waist", "legs", "feet", "ring1", "ring2", "trinket1", "trinket2"];
const DOLL_BOTTOM = ["mh", "oh", "ranged"];
const DOLL_ORDER = [...DOLL_LEFT, ...DOLL_RIGHT, ...DOLL_BOTTOM].filter((k) => k !== "shirt" && k !== "tabard");
const BIND_FR = { ON_ACQUIRE: "Lié quand ramassé", ON_EQUIP: "Lié quand équipé", ON_USE: "Lié quand utilisé", QUEST: "Objet de quête", TO_ACCOUNT: "Lié au compte" };
const INV_FR = {
  HEAD: "Tête", NECK: "Cou", SHOULDER: "Épaules", CLOAK: "Dos", CHEST: "Torse", ROBE: "Torse", WRIST: "Poignets",
  HAND: "Mains", WAIST: "Taille", LEGS: "Jambes", FEET: "Pieds", FINGER: "Doigt", TRINKET: "Bijou",
  WEAPON: "À une main", WEAPONMAINHAND: "Main droite", WEAPONOFFHAND: "Main gauche", TWOHWEAPON: "Deux mains",
  SHIELD: "Main gauche", HOLDABLE: "Tenu en main gauche", RANGED: "À distance", RANGEDRIGHT: "À distance",
  THROWN: "Armes de jet", RELIC: "Relique",
};
// Libellés des fiches officielles (blanc = caractéristiques, vert = le reste)
const TIP_FR = {
  ...STAT_FR, ATTACK_POWER: "Puissance d'attaque", RANGED_ATTACK_POWER: "Puissance d'attaque à distance",
  SPELL_POWER: "Puissance des sorts", CRIT_RATING: "Score de crit.", HASTE_RATING: "Score de hâte",
  BLOCK_VALUE: "Valeur de blocage", MANA_REGENERATION: "mana toutes les 5 s", HEALTH_REGEN: "vie toutes les 5 s",
  EXTRA_ARMOR: "Armure", FIRE_RESISTANCE: "Résistance au Feu", NATURE_RESISTANCE: "Résistance à la Nature",
  FROST_RESISTANCE: "Résistance au Givre", SHADOW_RESISTANCE: "Résistance à l'Ombre", ARCANE_RESISTANCE: "Résistance aux Arcanes",
  HEALTH: "points de vie",
};
const WHITE_STATS = new Set(["STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT", "FIRE_RESISTANCE", "NATURE_RESISTANCE", "FROST_RESISTANCE", "SHADOW_RESISTANCE", "ARCANE_RESISTANCE"]);
const DOLL = {}; // contexte de chaque mannequin affiché : objets et analyse par emplacement

function tipStat(k, v) {
  const n = Number.isInteger(v) ? v : fmt(v, 1);
  return `+${n} ${TIP_FR[k] || k.toLowerCase().replace(/_/g, " ")}`;
}

// Fiche d'objet présentée comme celle de l'armurerie officielle
function tooltipHtml(item, opts = {}) {
  const q = esc(item.quality || "COMMON");
  const isArmor = item.item_class === 4 && [1, 2, 3, 4, 6].includes(item.item_subclass);
  const right = item.item_class === 2 || isArmor ? subclassName(item) : "";
  const st = normStats(item.stats);
  const white = Object.entries(st).filter(([k]) => WHITE_STATS.has(k));
  const green = Object.entries(st).filter(([k]) => !WHITE_STATS.has(k));
  const lines = [];
  lines.push(`<div class="tt-name q-${q}">${esc(item.name_fr)}</div>`);
  if (BIND_FR[item.binding]) lines.push(`<div>${BIND_FR[item.binding]}</div>`);
  lines.push(`<div class="tt-row"><span>${esc(INV_FR[item.inventory_type] || "")}</span><span>${esc(right)}</span></div>`);
  if (item.weapon_dps) lines.push(`<div class="tt-row"><span>(${fmt(item.weapon_dps)} dégâts par seconde)</span><span>Vitesse ${fmt(item.weapon_speed, 2)}</span></div>`);
  if (item.armor) lines.push(`<div>${item.armor} Armure</div>`);
  for (const [k, v] of white) lines.push(`<div>${esc(tipStat(k, v))}</div>`);
  for (const [k, v] of green) lines.push(`<div class="tt-g">${esc(tipStat(k, v))}</div>`);
  // Effets : texte officiel FR si l'API l'a, sinon l'effet des fichiers du jeu
  const official = item.spells || [];
  for (const sp of official) lines.push(`<div class="tt-g">${esc(sp)}</div>`);
  if (!official.length) for (const e of item.effects || []) {
    if (e.k === "equip" && !Object.keys(e.s || {}).length) continue;
    const kind = e.k === "use" ? "Utiliser" : e.k === "proc" ? "Chances quand vous touchez" : "Équipé";
    const val = Object.keys(e.s || {}).length ? ` (${esc(statText(e.s))}${e.d ? ` pendant ${e.d} s` : ""})` : "";
    lines.push(`<div class="tt-g">${kind} : ${esc(e.n)}${val}</div>`);
  }
  // Ensemble
  const set = item.set_id ? SETS.get(item.set_id) : null;
  if (set) {
    const worn = opts.worn ?? 0, ids = set.item_ids || [];
    lines.push(`<div class="tt-set">${esc(set.name)} (${worn}/${ids.length})</div>`);
    if (!opts.compact) for (const id of ids) {
      const m = BY_ID.get(id);
      if (m) lines.push(`<div class="tt-piece${opts.wornIds?.has(id) ? " on" : ""}">${esc(m.name_fr)}</div>`);
    }
    for (const b of set.bonuses) {
      const on = worn >= b.c;
      // Texte officiel (une ligne par effet du palier), sinon la valeur lue dans les fichiers du jeu
      // Palier sans texte ni valeur connue : rien à afficher (pas de ligne « Ensemble : » vide)
      if (!b.t && !statText(b.s)) continue;
      const txt = b.t ? b.t.split("\n").map((l) => l.replace(/^\(\d+\)\s*/, "")).join(" · ") : `Ensemble : ${statText(b.s)}`;
      const check = b.src === "jeu" ? (b.chk === "ecart" ? ` <span class="tt-chk bad" title="Le texte officiel et les fichiers du jeu ne donnent pas la même valeur">≠</span>` : ` <span class="tt-chk" title="Valeur lue dans les fichiers du jeu${b.chk === "ok" ? ", identique au texte officiel" : ""}">✓</span>`) : "";
      lines.push(`<div class="tt-bonus${on ? " on" : ""}">(${b.c}) ${esc(txt)}${check}</div>`);
    }
  }
  // Niveau requis : toujours indiqué (les objets propres à Forever absents de l'API n'en ont pas encore : lu en jeu par l'addon)
  if (item.required_level > 1) lines.push(`<div class="tt-sp">Niveau ${item.required_level} requis</div>`);
  else if (!item.level_known && (item.item_level || 0) >= 20) lines.push(`<div class="tt-sp meta">Niveau requis : pas encore connu</div>`);
  else lines.push(`<div class="tt-sp">Aucun niveau requis</div>`);
  lines.push(`<div class="tt-ilvl">Niveau d'objet ${item.item_level ?? "?"}</div>`);
  return `<div class="tt">${iconHtml(item, "lg")}${lines.join("")}</div>`;
}

// Liens vers les bases de données (détails, commentaires, emplacements sur la carte)
// ---------- Cabine d'essayage 3D (efficient.games, mannequin du jeu avec les apparences officielles) ----------
const SLOT_3D = { HEAD: "head", SHOULDER: "shoulder", CLOAK: "back", CHEST: "chest", ROBE: "chest", BODY: "shirt", TABARD: "tabard",
  WRIST: "wrist", HAND: "hands", WAIST: "waist", LEGS: "legs", FEET: "feet", WEAPON: "mainhand", WEAPONMAINHAND: "mainhand",
  TWOHWEAPON: "mainhand", WEAPONOFFHAND: "offhand", SHIELD: "offhand", HOLDABLE: "offhand", RANGED: "ranged", RANGEDRIGHT: "ranged", THROWN: "ranged" };
const ARMOR_3D = { WARRIOR: "plate", PALADIN: "plate", HUNTER: "mail", SHAMAN: "mail", ROGUE: "leather", DRUID: "leather" };
function view3dUrl(items, sex, o = {}) {
  const q = new URLSearchParams({ race: String(o.race || raceId() || (raceFaction() === 2 ? 2 : 1)), sex, armor: ARMOR_3D[o.cls || profileClass()] || "cloth" });
  let n = 0;
  for (const it of items) {
    const slot = it && SLOT_3D[it.inventory_type];
    if (!slot || !it.appearance_id) continue;
    const k = slot === "mainhand" && q.has("mainhand") ? "offhand" : slot;
    if (!q.has(k)) { q.set(k, String(it.appearance_id)); n++; }
  }
  return n ? `https://efficient.games/wowf/transmogs/new?${q}` : "";
}
function view3dHtml(items, o = {}) {
  const m = view3dUrl(items, "male", o);
  if (!m) return "";
  const f = view3dUrl(items, "female", o);
  const miss = items.filter((it) => it && SLOT_3D[it.inventory_type] && !it.appearance_id).length;
  return `<div class="ext-links view3d"><span>👁 Voir en 3D :</span><a href="${esc(m)}" target="_blank" rel="noopener">Homme ↗</a><a href="${esc(f)}" target="_blank" rel="noopener">Femme ↗</a></div>` +
    (miss ? `<p class="meta center">${miss} pièce${miss > 1 ? "s" : ""} sans apparence connue pour l'instant (ajout en cours).</p>` : "");
}

function extLinks(id) {
  if (!id) return "";
  return `<div class="ext-links"><a href="https://www.wowhead.com/forever/fr/item=${id}" target="_blank" rel="noopener">Wowhead Forever ↗</a>` +
    `<a href="https://worldofwarcraft.judgehype.com/objet/${id}/" target="_blank" rel="noopener">JudgeHype ↗</a></div>`;
}

function dollSlotHtml(id, k, item, mark = {}) {
  if (k === "shirt" || k === "tabard") return `<div class="dslot deco" aria-hidden="true"></div>`;
  const label = CFG_LABEL[k];
  if (!item) return `<button class="dslot empty" data-doll="${id}" data-k="${k}" aria-label="${esc(label)} : vide"><span>${esc(label)}</span></button>`;
  return `<button class="dslot b-${esc(item.quality)}${mark.best ? " is-best" : ""}" data-doll="${id}" data-k="${k}" aria-label="${esc(label)} : ${esc(item.name_fr)}">
    ${(() => { const a = item.icon ? ICON(item.icon) : "", b = item.icon_url || "", src = a || b;
      return src ? `<img src="${esc(src)}"${a && b ? ` data-alt="${esc(b)}"` : ""} alt="" loading="lazy" decoding="async" onerror="icoErr(this)">` : ""; })()}
    <span class="ilvl">${item.item_level ?? ""}</span>
    ${mark.up ? `<span class="mk up" title="Amélioration disponible">▲</span>` : mark.best ? `<span class="mk best" title="Déjà le meilleur choix disponible">★</span>` : ""}
    ${mark.ench ? `<span class="mk ench" title="Pas d'enchantement">✦</span>` : ""}
  </button>`;
}

// Mannequin : objets par emplacement, analyse affichée dans la fiche au toucher
function dollHtml(id, cfg, { title = "", subtitle = "", kpis = "", marks = {}, extra = {}, worn = new Map() } = {}) {
  const twoHand = cfg.mh?.inventory_type === "TWOHWEAPON";
  const items = { ...cfg };
  if (twoHand) items.oh = null;
  const wornIds = new Set(Object.values(items).filter(Boolean).map((x) => x.id));
  DOLL[id] = { items, extra, worn, wornIds };
  const col = (keys) => keys.map((k) => dollSlotHtml(id, k, items[k], marks[k])).join("");
  return `<div class="doll">
    <div class="dcol">${col(DOLL_LEFT)}</div>
    <div class="dcenter"><div class="dtitle">${title}</div><div class="dsub">${subtitle}</div>${kpis}</div>
    <div class="dcol">${col(DOLL_RIGHT)}</div>
    <div class="dbottom">${col(DOLL_BOTTOM)}</div>
  </div>`;
}

function openSheet(id, k) {
  const ctx = DOLL[id];
  if (!ctx) return;
  const keys = DOLL_ORDER.filter((x) => ctx.items[x] || ctx.extra[x]);
  let i = Math.max(0, keys.indexOf(k));
  const box = $("#sheet");
  const show = () => {
    const key = keys[i], it = ctx.items[key];
    $("#sheetBody").innerHTML = `<div class="sheet-slot">${esc(CFG_LABEL[key])}</div>
      ${it ? tooltipHtml(it, { worn: it.set_id ? ctx.worn.get(it.set_id) : 0, wornIds: ctx.wornIds }) : `<p class="meta">Emplacement vide</p>`}
      ${it ? obtainHtml(it) : ""}
      ${ctx.extra[key] ? `<div class="sheet-extra">${ctx.extra[key]}<p class="meta hint-tap">Touche un objet proposé pour voir sa fiche complète.</p></div>` : ""}
      ${it ? extLinks(it.id) : ""}`;
    $("#sheetBody").scrollTop = 0;
  };
  // Objet proposé : même présentation que l'objet porté (fiche officielle + comment l'obtenir), retour à l'emplacement
  $("#sheetBody").onclick = (ev) => {
    if (ev.target.closest("a")) return;
    if (ev.target.closest(".sheet-back")) { show(); return; }
    const row = ev.target.closest(".sheet-extra .item[data-id]");
    const x = row && BY_ID.get(Number(row.dataset.id));
    if (!x) return;
    const key = keys[i], cur = ctx.items[key];
    const g = cur ? scoreItem(x, $("#profile").value, CFG.find(([k]) => k === key)?.[2]) - scoreItem(cur, $("#profile").value, CFG.find(([k]) => k === key)?.[2]) : null;
    $("#sheetBody").innerHTML = `<button class="sheet-back" type="button">‹ ${esc(CFG_LABEL[key])} : objet porté</button>
      ${tooltipHtml(x, { worn: 0, wornIds: ctx.wornIds })}
      ${g != null ? `<div class="sheet-gain ${g >= 0 ? "up" : "down"}">${g >= 0 ? "+" : ""}${fmt(g)} par rapport à ${esc(cur.name_fr)}</div>` : ""}
      ${obtainHtml(x)}
      ${extLinks(x.id)}`;
    $("#sheetBody").scrollTop = 0;
  };
  $("#sheetPrev").onclick = () => { i = (i - 1 + keys.length) % keys.length; show(); };
  $("#sheetNext").onclick = () => { i = (i + 1) % keys.length; show(); };
  show();
  box.hidden = false;
  document.body.classList.add("noscroll");
}
function openItemSheet(item) {
  if (!item) return;
  const key = $("#profile").value;
  $("#sheetBody").onclick = null;
  $("#sheetBody").innerHTML = `${tooltipHtml(item, {})}
    <div class="kv"><span>Score (${esc(profile().name)})</span><b>${fmt(scoreItem(item, key))}</b></div>
    ${obtainHtml(item)}${extLinks(item.id)}${view3dHtml([item])}`;
  $("#sheetBody").scrollTop = 0;
  $("#sheet").classList.add("single");
  $("#sheet").hidden = false;
  document.body.classList.add("noscroll");
}
function closeSheet() { $("#sheet").classList.remove("single"); $("#sheet").hidden = true; document.body.classList.remove("noscroll"); }

// ---------- Onglet « Meilleur équipement » ----------
function renderBest() {
  const key = $("#profile").value;
  // Toujours : objets disponibles en jeu, portables par la classe, toutes qualités, effets comptés (pas d'option à régler)
  const opts = { key, usable: true, hideBop: !!$("#hideBop")?.checked, minQ: 0, live: true };
  const res = optimize(opts);
  const twoHand = res.cfg.mh?.inventory_type === "TWOHWEAPON";
  const rows = CFG.filter(([k]) => !(k === "oh" && twoHand) && res.cfg[k]).map(([k, , slotId]) => {
    const it = res.cfg[k];
    return `<div class="cslot"><div class="chead"><span>${CFG_LABEL[k]}${k === "mh" && twoHand ? " (deux mains)" : ""}</span></div>
      ${itemHtml(it, scoreItem(it, key, slotId), { worn: it.set_id ? res.counts.get(it.set_id) : undefined })}
      ${enchantHtml(slotId, key, it)}</div>`;
  }).join("");
  // Armes : seulement la formule retenue (deux mains OU main droite + main gauche), et jamais un emplacement vide pour la classe
  const alts = SLOTS.filter((slot) => !(twoHand ? [161, 17] : [16]).includes(slot.id)).map((slot) => {
    const k = slot.id === 16 || slot.id === 161 ? "mh" : slot.id === 17 ? "oh" : null;
    const list = candidates(slot, { ...opts }).filter((x) => !k || weaponStyleOk(x.it, k, key)).slice(0, slot.pair ? 4 : 3);
    if (!list.length && [16, 161, 17, 18].includes(slot.id)) return "";
    const body = list.length ? list.map((x) => itemHtml(x.it, x.s)).join("") : `<div class="meta">Rien de pertinent pour cette spé.</div>`;
    return `<details class="slot"><summary><h3>${slot.name}</h3></summary>${body}</details>`;
  }).join("");
  const wst = weaponStyle(key);
  const weaponNote = wst ? `Spé jouée en ${WEAPON_STYLE_FR[wst]} : les coefficients de la simulation sont calculés ainsi.` : twoHand ? "Arme à deux mains : meilleure que toute combinaison main droite + main gauche pour cette spé."
    : res.cfg.mh ? (canDW(profileClass()) && res.cfg.oh?.item_class === 2 ? "Deux armes à une main : meilleur que l'arme à deux mains pour cette spé." : "Arme à une main + main gauche : meilleur que l'arme à deux mains pour cette spé.") : "";
  const extra = {};
  const candsBest = cfgCandidates(opts);
  for (const [k, , slotId] of CFG) {
    const it = res.cfg[k];
    if (!it) continue;
    // Autres choix pour cet emplacement : écart réel avec l'équipement optimal (ensembles et plafond compris)
    const alt = (candsBest[k] || []).filter((x) => x.id !== it.id && !Object.values(res.cfg).some((c) => c?.id === x.id))
      .map((x) => { const t = { ...res.cfg, [k]: x }; if (k === "mh" && x.inventory_type === "TWOHWEAPON") t.oh = null; return { x, g: validCfg(t) ? cfgScore(t, key).score - res.score : null }; })
      .filter((y) => y.g != null).sort((a, b) => b.g - a.g).slice(0, 3);
    extra[k] = `<div class="kv"><span>Score (${esc(profile().name)})</span><b>${fmt(scoreItem(it, key, slotId))}</b></div>${enchantHtml(slotId, key, it)}
      ${alt.length ? `<div class="sub">Autres choix (écart avec l'optimal)</div>${alt.map((y) => propHtml(y.x, scoreItem(y.x, key, slotId), { gain: y.g })).join("")}` : ""}`;
  }
  const setPts = [...res.counts].reduce((a, [sid, c]) => a + setBonusScore(sid, c, key), 0);
  const ilvls = CFG.map(([k]) => res.cfg[k]).filter((x) => x?.item_level).map((x) => x.item_level);
  $("#bestList").innerHTML = `<div class="card summary">
      ${dollHtml("best", res.cfg, {
        title: "Équipement optimal", subtitle: esc(profile().name),
        kpis: `<div class="dkpi"><span>Score</span><b>${fmt(res.score, 0)}</b></div><div class="dkpi"><span>Dont ensembles</span><b>${fmt(setPts, 0)}</b></div><div class="dkpi"><span>iLvl moyen</span><b>${ilvls.length ? fmt(ilvls.reduce((a, b) => a + b, 0) / ilvls.length, 1) : "—"}</b></div>`,
        extra, worn: res.counts,
      })}
      <p class="meta center">Touche un objet pour voir sa fiche.</p>
      ${view3dHtml(CFG.filter(([k]) => !(k === "oh" && twoHand)).map(([k]) => res.cfg[k]))}
      ${capsHtml(res.cfg, key)}
      ${setsSummaryHtml(res.counts, key)}
      ${placesHtml(CFG.filter(([k]) => res.cfg[k] && !(k === "oh" && twoHand)).map(([k]) => ({ it: res.cfg[k], k, g: 0 })), "Où trouver cet équipement")}
    </div>
    <details class="detail-list"><summary>Liste détaillée</summary>${rows}</details>
    <h3 class="alt-title">Autres choix par emplacement (objet seul)</h3>
    ${weaponNote ? `<p class="meta">⚔ ${esc(weaponNote)}</p>` : ""}
    <div class="slots">${alts}</div>`;
}

function renderSearch() {
  const q = $("#q").value.trim().toLowerCase();
  const slotIdx = $("#slotFilter").value;
  const cls = profileClass(), key = $("#profile").value;
  if (q.length < 2 && slotIdx === "") { $("#searchResults").innerHTML = `<p class="meta">Tape au moins 2 lettres ou choisis un emplacement.</p>`; return; }
  const slot = slotIdx === "" ? null : SLOTS[Number(slotIdx)];
  const src = $("#srcFilter")?.value || "", sort = $("#sortBy")?.value || "score";
  const fold = (s) => (s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  const fq = fold(q);
  const all = ITEMS.filter((it) => (!fq || fold(it.name_fr).includes(fq) || fold(it.name_en).includes(fq))
      && (!slot || fitsSlot(it, slot, cls)) && (!$("#searchUsable").checked || canUse(it, cls))
      && (!$("#searchLive").checked || it.live)
      && (!src || (src === "world" ? !(it.sources || []).length || (it.sources || []).some((x) => srcKind(x) === "world") : (it.sources || []).some((x) => srcKind(x) === src))))
    .map((it) => ({ it, s: scoreItem(it, key, slot?.id) }));
  const cmp = { score: (a, b) => b.s - a.s, ilvl: (a, b) => (b.it.item_level || 0) - (a.it.item_level || 0) || b.s - a.s, lvl: (a, b) => (b.it.required_level || 0) - (a.it.required_level || 0) || b.s - a.s }[sort];
  const rows = all.sort(cmp).slice(0, 60);
  $("#searchResults").innerHTML = rows.length
    ? `<p class="meta">${all.length.toLocaleString("fr")} objet${all.length > 1 ? "s" : ""}${all.length > 60 ? " (60 premiers affichés)" : ""} · touche un objet pour sa fiche</p><div class="slot">${rows.map((x) => itemHtml(x.it, x.s)).join("")}</div>`
    : `<p class="meta">Aucun objet trouvé. Essaie sans accents ou décoche « Disponibles en jeu ».</p>`;
}

// ---------- Mon personnage ----------
function parseExport(code) {
  const parts = code.trim().split("|");
  if (!/^WFO[12]$/.test(parts[0]) || parts.length < 6) throw new Error("Code invalide : il doit commencer par WFO2| (ou WFO1|)");
  // WFO2 ajoute la race (identifiant Blizzard) après le nom
  const v2 = parts[0] === "WFO2";
  const [, cls, prof, level, name] = parts;
  const race = v2 ? Number(parts[5]) || 0 : 0;
  const eqStr = parts[v2 ? 6 : 5] || "", bagStr = parts[v2 ? 7 : 6] || "";
  const equipped = {}, enchants = {};
  for (const pair of eqStr.split(",").filter(Boolean)) {
    const [slot, id, ench] = pair.split(":").map(Number);
    if (slot && id) { equipped[slot] = id; if (ench) enchants[slot] = ench; }
  }
  const bags = bagStr.split(",").map(Number).filter(Boolean);
  // Toucher hors équipement (talents, race), ajouté en 3.6 : « mêlée/distance/sorts »
  const hp = v2 && parts[8] ? parts[8].split("/").map(Number) : null;
  const hit = hp && hp.length === 3 && hp.every((x) => Number.isFinite(x) && x >= 0 && x < 30) ? { melee: hp[0], ranged: hp[1], spell: hp[2] } : null;
  // Talents (addon 3.8) : « répartition;build suivi;% en place;prochains points / … »
  let talents = null;
  if (v2 && parts[9]) {
    const [split, build, pctT, next] = parts[9].split(";");
    if (/^\d+(\/\d+)*$/.test(split || "")) talents = { split, build: build || "", pct: Number(pctT) || 0, next: (next || "").split("/").map((x) => x.trim()).filter(Boolean) };
  }
  // Origine de la spé (addon 3.9.3) : A = détectée d'après les talents (ou l'arme), C = choisie dans l'addon
  const specSrc = v2 && /^[AC]$/.test(parts[10] || "") ? parts[10] : "";
  return { cls, prof, level: Number(level) || 60, name, race, equipped, enchants, bags, hit, talents, specSrc };
}

function talentsHtml(t, level) {
  if (!t) return "";
  const budget = Math.max(0, (level || 60) - 9);
  const spent = t.split.split("/").reduce((a, b) => a + Number(b), 0);
  const free = Math.max(0, budget - spent);
  return `<h3>Talents</h3><div class="card talents">
    <p><b>${esc(t.split)}</b>${free ? ` · <span class="warnc">${free} point${free > 1 ? "s" : ""} à placer</span>` : ""}</p>
    ${t.build ? `<p>Build suivi : <b>${esc(t.build)}</b> · <span class="${t.pct >= 99 ? "up" : ""}">${fmt(t.pct, 0)} % en place</span></p>` : ""}
    ${t.next.length ? `<p class="meta">Prochains points : ${t.next.map(esc).join(", ")}</p>` : (t.build ? `<p class="up">✓ Tes talents suivent ce build.</p>` : "")}
    <p class="meta">Calculé en jeu par l'addon (page Talents · Builds conseillés), d'après les builds de ForeverDB.</p>
  </div>`;
}

const NO_ENCHANT_SLOTS = new Set([2, 6, 11, 12, 13, 14]);
const PAIR_OF = { ring1: "ring2", ring2: "ring1", trinket1: "trinket2", trinket2: "trinket1" };

function analyze() {
  const out = $("#charResult");
  let d;
  try { d = parseExport($("#exportCode").value); } catch (e) { out.innerHTML = `<p class="down">${esc(e.message)}</p>`; return; }
  try { localStorage.setItem("wf_export", $("#exportCode").value.trim()); } catch { /* */ }
  CHAR_HIT = d.hit ? { cls: d.cls, ...d.hit } : null;
  IMPORTED = PROFILES[d.prof] ? { prof: d.prof, src: d.specSrc, split: d.talents?.split || "", name: d.name } : null;
  $("#onboard").hidden = true;
  // Un nouveau personnage importé fixe la spé, le niveau et la race pour tout le site (Meilleur équipement compris).
  // Un simple recalcul (changement de réglage, démarrage) garde ce que tu as choisi, par exemple niveau 40.
  if (!analyze.keep) {
  const before = [$("#profile").value, $("#maxlvl").value, $("#race")?.value].join("|");
  if (PROFILES[d.prof]) setProfile(d.prof);
  $("#maxlvl").value = d.level;
  if (d.race && RACES.has(d.race) && $("#race")) { $("#race").value = String(d.race); updateRaceNote(); }
  if (!analyze.silent && before !== [$("#profile").value, $("#maxlvl").value, $("#race")?.value].join("|")) {
    try { localStorage.setItem("wf_profile", $("#profile").value); localStorage.setItem("wf_lvl", $("#maxlvl").value); localStorage.setItem("wf_race", $("#race")?.value || ""); } catch { /* */ }
    SCORE_CACHE.clear(); setTimeout(() => { renderBest(); renderSearch(); }, 0);
  }
  }
  const key = $("#profile").value;
  const p = PROFILES[key];
  const bagSet = new Set(d.bags);

  // configuration actuelle
  const curCfg = {};
  for (const [slot, id] of Object.entries(d.equipped)) { const k = EXPORT_TO_CFG[slot]; if (k) curCfg[k] = BY_ID.get(id) || null; }
  // Porté par ce personnage : obtenable par sa faction, même si les sources connues n'en citent qu'une
  const cf = RACES.get(d.race)?.faction;
  for (const it of Object.values(curCfg)) if (it && cf && it.faction && it.faction !== cf && (it.sources || []).length) it.faction = null;
  const cur = cfgScore(curCfg, key);
  analyze.curCfg = curCfg; analyze.curKey = key; // onglet Donjons : gain de chaque objet sur cet équipement
  if (typeof renderDungeons === "function") setTimeout(renderDungeons, 0);
  let ilvlSum = 0, ilvlN = 0;
  for (const [k] of CFG) { const it = curCfg[k]; if (it?.item_level && !(k === "oh" && curCfg.mh?.inventory_type === "TWOHWEAPON")) { const w = it.inventory_type === "TWOHWEAPON" ? 2 : 1; ilvlSum += it.item_level * w; ilvlN += w; } }

  // plan optimal : tout ce qui est disponible en jeu à ton niveau, sacs compris
  const opts = { key, cls: d.cls, lvl: d.level, usable: true, minQ: 0, live: true };
  const best = optimize(opts, { ...curCfg });
  // Doigts et bijoux : un objet déjà porté reste à sa place dans le plan (l'ordre des deux emplacements ne compte pas)
  for (const [a, b] of [["ring1", "ring2"], ["trinket1", "trinket2"]]) {
    const A = best.cfg[a], B = best.cfg[b];
    if ((A && curCfg[b]?.id === A.id) || (B && curCfg[a]?.id === B.id)) { best.cfg[a] = B; best.cfg[b] = A; }
  }

  // gain réel d'un échange, bonus d'ensemble compris
  const swapGain = (k, it) => {
    const t = { ...curCfg, [k]: it };
    if (k === "mh" && it.inventory_type === "TWOHWEAPON") t.oh = null;
    return cfgScore(t, key).score - cur.score;
  };

  const missingEnch = [], cards = [], plan = [], marks = {}, extra = {};
  const candsAll = cfgCandidates(opts);
  const slotDefOf = (k) => (k === "mh" ? MH_SLOT : SLOTS[CFG.find((c) => c[0] === k)[1]]);
  for (const [k, , slotId] of CFG) {
    const exSlot = CFG_TO_EXPORT[k];
    const it = curCfg[k];
    if (k === "oh" && curCfg.mh?.inventory_type === "TWOHWEAPON") continue;
    const tgt = best.cfg[k];
    if (tgt && tgt.id !== it?.id && !(k === "oh" && best.cfg.mh?.inventory_type === "TWOHWEAPON")) plan.push({ k, it: tgt, inBag: bagSet.has(tgt.id) });
    // améliorations seules (bonus d'ensemble perdus/gagnés compris)
    // Doigts et bijoux : une amélioration va à l'emplacement où elle rapporte le plus (elle remplace le plus faible des deux),
    // pour ne pas conseiller de retirer le meilleur bijou alors que c'est l'autre qu'il faut changer
    const pair = PAIR_OF[k];
    const ups = candsAll[k].filter((x) => x.id !== it?.id && !Object.values(curCfg).some((c) => c?.id === x.id))
      .map((x) => ({ x, g: swapGain(k, x) })).filter((y) => y.g > 0.05 && (!pair || y.g >= swapGain(pair, y.x) - (k.endsWith("2") ? 0 : -0.001)))
      .sort((a, b) => b.g - a.g).slice(0, 3);
    const bagUp = d.bags.map((id) => BY_ID.get(id)).filter((x) => x && fitsSlot(x, slotDefOf(k), d.cls) && canUse(x, d.cls) && (x.required_level ?? 0) <= d.level)
      .map((x) => ({ x, g: swapGain(k, x) })).filter((y) => y.g > 0.05).sort((a, b) => b.g - a.g)[0];

    let enchLine = "";
    if (!NO_ENCHANT_SLOTS.has(exSlot) && it) {
      const curE = d.enchants[exSlot] ? ENCH_BY_EFFECT.get(d.enchants[exSlot]) : null;
      const be = bestEnchant(exSlot, key, it);
      const curS = curE ? scoreStats(curE.stats, key) : 0;
      const curProc = curE && PROC_ENCHANTS.includes(curE.effect_id);
      if (!d.enchants[exSlot] && be) missingEnch.push(CFG_LABEL[k]);
      enchLine = `<div class="ench">✦ ${curE ? `Enchanté : <b>${esc(curE.name)}</b>` : d.enchants[exSlot] ? `Enchanté (#${d.enchants[exSlot]})` : `<span class="down">Pas d'enchantement</span>`}
        ${curProc ? ` <span class="up">✓ enchantement à effet</span>${be ? `<div class="meta">En stats, le meilleur serait ${esc(be.e.name)} (${esc(enchantStatLine(be.e))}) : à comparer en jeu.</div>` : ""}`
          : be && (!curE || be.s > curS + 0.05) ? ` → conseillé : <b>${esc(be.e.name)}</b> <span class="meta">(${esc(enchantStatLine(be.e))})</span>` : curE ? ` <span class="up">✓</span>` : ""}</div>`;
    }
    // Repères d'après le plan optimal complet (combinaisons et ensembles compris), pas d'après un échange isolé :
    // garder une pièce d'ensemble n'est « le meilleur » que si le plan la garde aussi.
    const planSwap = !!(tgt && tgt.id !== it?.id && !(k === "oh" && best.cfg.mh?.inventory_type === "TWOHWEAPON"));
    marks[k] = { up: planSwap, best: !!it && !planSwap, ench: !NO_ENCHANT_SLOTS.has(exSlot) && it && !d.enchants[exSlot] && !!bestEnchant(exSlot, key, it) };
    if (!it && !ups.length && !bagUp) continue;
    const pct = (g) => (it ? (g / Math.max(1, scoreItem(it, key, slotId))) * 100 : null);
    const brk = (x) => {
      if (!it?.set_id || it.set_id === x.set_id) return "";
      const lost = setBonusScore(it.set_id, cur.counts.get(it.set_id) || 0, key) - setBonusScore(it.set_id, (cur.counts.get(it.set_id) || 0) - 1, key);
      return lost > 0 ? `⚠ casse ${esc(SETS.get(it.set_id)?.name || "l'ensemble")} (−${fmt(lost)} de bonus, déjà déduit)` : "";
    };
    extra[k] = `${it ? `<div class="kv"><span>Score (${esc(p.name)})</span><b>${fmt(scoreItem(it, key, slotId))}</b></div>` : ""}${enchLine}
      ${bagUp ? `<div class="sub">🎒 Mieux dans tes sacs</div>${propHtml(bagUp.x, scoreItem(bagUp.x, key, slotId), { gain: bagUp.g, pct: pct(bagUp.g), note: brk(bagUp.x) })}` : ""}
      ${!planSwap && it ? `<div class="sub top">★ Gardé dans le plan optimal</div>` : ""}
      ${ups.length ? `<div class="sub ${planSwap ? "up" : ""}">${planSwap ? "⬆ À aller chercher" : "Si tu ne changes que cet objet (le plan optimal fait mieux en changeant d'autres pièces)"}</div>${ups.map((y) => propHtml(y.x, scoreItem(y.x, key, slotId), { gain: y.g, pct: pct(y.g), note: brk(y.x) })).join("")}` : ""}
      ${planSwap && !ups.some((y) => y.x.id === tgt.id) && bagUp?.x.id !== tgt.id ? `<div class="sub up">⬆ Dans le plan optimal (à changer avec d'autres pièces)</div>${propHtml(tgt, scoreItem(tgt, key, slotId), { note: `Seul, cet échange ne rapporte rien${it?.set_id ? ` (il casse ${esc(SETS.get(it.set_id)?.name || "l'ensemble")})` : ""} ; avec les autres changements du plan, il fait partie du meilleur équipement. Bonus d'ensemble perdus déjà déduits.` })}` : ""}
`;
    cards.push(`<div class="cslot">
      <div class="chead"><span>${CFG_LABEL[k]}${it?.inventory_type === "TWOHWEAPON" ? " (deux mains)" : ""}</span><span class="score">${it ? fmt(scoreItem(it, key, slotId)) : "—"}</span></div>
      ${it ? itemHtml(it, scoreItem(it, key, slotId), { worn: it.set_id ? cur.counts.get(it.set_id) : undefined }) : `<div class="meta">${d.equipped[exSlot] ? `Objet #${d.equipped[exSlot]} inconnu des fichiers du jeu` : "Emplacement vide"}</div>`}
      ${enchLine}
      ${bagUp ? `<div class="sub">🎒 Mieux dans tes sacs</div>${itemHtml(bagUp.x, scoreItem(bagUp.x, key, slotId), { gain: bagUp.g, pct: pct(bagUp.g), note: brk(bagUp.x) })}` : ""}
      ${ups.length ? `<details class="ups"><summary>⬆ ${ups.length} amélioration${ups.length > 1 ? "s" : ""} à aller chercher</summary>${ups.map((y) => itemHtml(y.x, scoreItem(y.x, key, slotId), { gain: y.g, pct: pct(y.g), note: brk(y.x) })).join("")}</details>` : `<div class="sub up">✓ Déjà le meilleur choix disponible</div>`}
    </div>`);
  }
  const avg = ilvlN ? ilvlSum / ilvlN : 0;
  const gainAll = best.score - cur.score;
  updateSpecNote();
  out.innerHTML = `<div class="card summary">
      ${specLineHtml(key)}
      ${dollHtml("char", curCfg, {
        title: `<span class="cls-${esc(d.cls)}">${esc(d.name)}</span>`,
        subtitle: `${d.level} ${esc(RACES.get(d.race)?.name_fr || "")} ${esc(CLASS_FR[d.cls] || d.cls)}<br>${esc(p.name)}`,
        kpis: `<div class="dkpi"><span>iLvl moyen</span><b>${fmt(avg, 1)}</b></div><div class="dkpi"><span>Score</span><b>${fmt(cur.score, 0)}</b></div><div class="dkpi"><span>Optimal</span><b class="up">${fmt(best.score, 0)}</b></div>`,
        marks, extra, worn: cur.counts,
      })}
      <p class="meta center">Touche un objet pour sa fiche et son analyse · <span class="topc">★</span> gardé dans le plan optimal · <span class="up">▲</span> à changer · <span class="warnc">✦</span> sans enchantement</p>
      ${view3dHtml(CFG.map(([k]) => curCfg[k]))}
      ${talentsHtml(d.talents, d.level)}
      ${capsHtml(curCfg, key)}
      ${missingEnch.length ? `<p class="warn">✦ Sans enchantement : ${missingEnch.map(esc).join(", ")}</p>` : ""}
      ${setsSummaryHtml(cur.counts, key)}
      ${placesHtml(plan.filter((x) => !x.inBag).map((x) => ({ it: x.it, k: x.k, g: swapGain(x.k, x.it) })), "Où aller en priorité")}
      ${plan.length ? `<h3>Plan optimal (+${fmt(gainAll, 0)}, ensembles compris)</h3><ol class="prio">${plan.map((x) => `<li class="item-link" data-id="${x.it.id}">${iconHtml(x.it, "sm")}<span><b>${CFG_LABEL[x.k]}</b> : <span class="q-${esc(x.it.quality)}">${esc(x.it.name_fr)}</span>${x.inBag ? ` <span class="badge tag">dans tes sacs</span>` : ""}<br><span class="meta">${esc(sourceLine(x.it, 1))}</span></span><span></span></li>`).join("")}</ol>` : `<p class="up">✓ Ton équipement est déjà optimal avec ce qui est disponible.</p>`}
      ${setsSummaryHtml(best.counts, key).replace("Bonus d'ensemble actifs", "Ensembles dans le plan optimal")}
    </div>
    <details class="detail-list"><summary>Analyse détaillée par emplacement</summary>${cards.join("")}</details>`;
  if (!analyze.silent) out.scrollIntoView({ behavior: "smooth", block: "start" });
}

function fillRaces() {
  const sel = $("#race");
  if (!sel) return;
  const saved = (() => { try { return localStorage.getItem("wf_race"); } catch { return null; } })();
  sel.innerHTML = `<option value="">Toutes races</option>` + [1, 2].map((f) => `<optgroup label="${f === 1 ? "Alliance" : "Horde"}">${
    [...RACES.values()].filter((r) => r.faction === f).map((r) => `<option value="${r.id}">${esc(r.name_fr)}</option>`).join("")}</optgroup>`).join("");
  if (saved && RACES.has(Number(saved))) sel.value = saved;
  updateRaceNote();
}
function updateRaceNote() {
  const n = $("#raceNote"); if (!n) return;
  const r = RACES.get(raceId());
  n.textContent = r ? `${r.faction === 1 ? "Alliance" : r.faction === 2 ? "Horde" : ""} · ${RACE_NOTES[r.id] || "Aucun trait racial qui change la valeur des objets."}` : "";
}

// ---------- Interface ----------
function setupTabs() {
  document.querySelectorAll(".tab").forEach((b) => b.addEventListener("click", () => {
    document.querySelectorAll(".tab").forEach((x) => x.classList.toggle("active", x === b));
    document.querySelectorAll(".panel").forEach((p) => p.classList.toggle("active", p.id === "tab-" + b.dataset.tab));
    document.body.dataset.tab = b.dataset.tab;
    try { localStorage.setItem("wf_tab", b.dataset.tab); } catch { /* */ }
    scrollTo({ top: 0, behavior: "smooth" });
  }));
}

function syncTopHeight() {
  document.documentElement.style.setProperty("--top-h", document.querySelector(".top").offsetHeight + "px");
  if ("serviceWorker" in navigator && location.protocol === "https:") navigator.serviceWorker.register("sw.js").catch(() => {});
}

let renderTimer;
// Libellés des emplacements d'armes selon la classe : un chasseur n'a pas de relique, un prêtre a une baguette…
const RANGED_LABEL = { HUNTER: "Distance", WARRIOR: "Distance", ROGUE: "Distance", PALADIN: "Relique", DRUID: "Relique", SHAMAN: "Relique", PRIEST: "Baguette", MAGE: "Baguette", WARLOCK: "Baguette" };
function updateClassLabels() {
  const cls = profileClass();
  const r = RANGED_LABEL[cls] || "Distance / relique";
  CFG_LABEL.ranged = r;
  const sr = SLOTS.find((x) => x.id === 18); if (sr) sr.name = r;
  const oh = SLOTS.find((x) => x.id === 17);
  if (oh) oh.name = cls === "WARRIOR" ? "Main gauche (arme ou bouclier)" : DUAL_WIELD.has(cls) ? "Main gauche" : ["PALADIN", "SHAMAN"].includes(cls) ? "Main gauche (bouclier ou tenu)" : "Main gauche (tenu en main)";
  CFG_LABEL.oh = "Main gauche";
  const sel = $("#slotFilter");
  if (sel) [...sel.options].forEach((o) => { if (o.value !== "") o.textContent = SLOTS[Number(o.value)].name; });
}

// Spé du personnage importé et d'où elle vient : détectée par l'addon d'après ses talents, choisie dans l'addon,
// ou changée ici sur le site (avec un lien pour revenir à celle de l'addon)
let IMPORTED = null;
function specShort(key) { return PROFILES[key] ? PROFILES[key].name.replace(/^[^–-]+[–-]\s*/, "") : ""; }
function specOrigin(imp) {
  if (imp.src === "C") return "choisie dans l'addon";
  return imp.split ? `détectée par l'addon d'après tes talents (${esc(imp.split)})` : "reprise de l'addon";
}
function specLineHtml(key) {
  const imp = IMPORTED;
  if (!imp) return "";
  const same = key === imp.prof;
  const how = same ? specOrigin(imp)
    : `changée ici · l'addon indique ${esc(specShort(imp.prof))} · <a href="#" data-specreset>revenir à ${esc(specShort(imp.prof))}</a>`;
  return `<div class="specline"><div><span class="lbl">Spécialisation</span><b>${esc(specShort(key))}</b>
    <span class="meta">${how}. Le score, les conseils et le plan optimal suivent cette spé.</span></div>
    <button type="button" class="btn ghost sm" data-specchange>Changer de spé</button></div>`;
}
function updateSpecNote() {
  const n = $("#specNote"); if (!n) return;
  const imp = IMPORTED, key = $("#profile").value;
  if (!imp) { n.innerHTML = ""; return; }
  const who = esc(imp.name || "ton personnage");
  if (key === imp.prof) n.innerHTML = `Spé de ${who} : ${specOrigin(imp).replace("tes talents", "ses talents")}.`;
  else if (PROFILES[key]?.cls === PROFILES[imp.prof].cls) n.innerHTML = `Spé changée ici (l'addon indique ${esc(specShort(imp.prof))} pour ${who}) · <a href="#" data-specreset>revenir à ${esc(specShort(imp.prof))}</a>`;
  else n.innerHTML = `Classe changée ici · <a href="#" data-specreset>revenir à ${who}</a>`;
}

// Spés de la classe (nom sans la classe : « Maîtrise des bêtes »), en gardant la dernière choisie pour cette classe
function fillSpecs(cls, key) {
  const sel = $("#profile");
  const keys = ORDER.filter((k) => PROFILES[k].cls === cls);
  sel.innerHTML = keys.map((k) => `<option value="${k}">${esc(specShort(k))}</option>`).join("");
  let last = null; try { last = localStorage.getItem("wf_spec_" + cls); } catch { /* */ }
  sel.value = key && keys.includes(key) ? key : last && keys.includes(last) ? last : keys[0];
}
function setProfile(key) {
  if (!PROFILES[key]) return;
  $("#cls").value = PROFILES[key].cls;
  fillSpecs(PROFILES[key].cls, key);
}

function rerender() {
  updateClassLabels();
  try { localStorage.setItem("wf_spec_" + profileClass(), $("#profile").value); } catch { /* */ }
  const lv = $("#maxlvl"); const n = Math.min(60, Math.max(1, Math.round(Number(lv.value) || 60))); if (String(n) !== lv.value) lv.value = n;
  try { localStorage.setItem("wf_profile", $("#profile").value); localStorage.setItem("wf_lvl", $("#maxlvl").value); localStorage.setItem("wf_race", $("#race")?.value || ""); } catch { /* */ }
  updateRaceNote();
  updateSpecNote();
  SCORE_CACHE.clear();
  clearTimeout(renderTimer);
  renderTimer = setTimeout(() => {
    renderBest(); renderSearch();
    if (typeof renderDungeons === "function") renderDungeons();
    if ($("#charResult").innerHTML && $("#exportCode").value.trim()) { analyze.silent = analyze.keep = true; analyze(); analyze.silent = analyze.keep = false; }
  }, 30);
}

async function main() {
  setupTabs();
  // Fiches : composants, coûts et grades chargés à l'ouverture
  new MutationObserver(() => fillExtras($("#sheetBody"))).observe($("#sheetBody"), { childList: true, subtree: true });
  document.addEventListener("click", (e) => {
    const b = e.target.closest("[data-doll]");
    if (b) { $("#sheet").classList.remove("single"); openSheet(b.dataset.doll, b.dataset.k); return; }
    // Tout objet d'une liste (hors fiche ouverte) : sa fiche complète
    const row = !e.target.closest("#sheet") && !e.target.closest("a, summary") && e.target.closest(".item[data-id], .item-link[data-id]");
    if (row) { openItemSheet(BY_ID.get(Number(row.dataset.id))); return; }
    const go = e.target.closest("[data-goto]");
    if (go) { e.preventDefault(); document.querySelector(`.tab[data-tab="${go.dataset.goto}"]`)?.click(); }
    if (e.target.closest(".onboard-x")) { $("#onboard").hidden = true; try { localStorage.setItem("wf_onboarded", "1"); } catch { /* */ } }
    // Spé : « Changer de spé » mène au choix en haut de la page ; « revenir à… » reprend la spé de l'addon
    if (e.target.closest("[data-specchange]")) {
      const sel = $("#profile");
      window.scrollTo({ top: 0, behavior: "smooth" });
      sel.focus({ preventScroll: true });
      try { sel.showPicker?.(); } catch { /* le navigateur ouvre la liste au clic */ }
      sel.classList.add("flash"); setTimeout(() => sel.classList.remove("flash"), 1800);
    }
    const sr = e.target.closest("[data-specreset]");
    if (sr && IMPORTED) { e.preventDefault(); setProfile(IMPORTED.prof); rerender(); }
  });
  $("#sheetClose").addEventListener("click", closeSheet);
  $("#sheet").addEventListener("click", (e) => { if (e.target.id === "sheet") closeSheet(); });
  addEventListener("keydown", (e) => {
    if ($("#sheet").hidden) return;
    if (e.key === "Escape") closeSheet(); else if (e.key === "ArrowLeft") $("#sheetPrev").click(); else if (e.key === "ArrowRight") $("#sheetNext").click();
  });
  syncTopHeight();
  addEventListener("resize", syncTopHeight);
  const pj = await fetch("profiles.json?v=24").then((r) => r.json());
  PROFILES = pj.profiles; ORDER = pj.order;
  // Classe et spécialisation séparées : la liste des spés suit la classe choisie
  const clsSel = $("#cls");
  const classes = [...new Set(ORDER.map((k) => PROFILES[k].cls).filter((c) => CLASS_FR[c]))];
  clsSel.innerHTML = classes.map((c) => `<option value="${c}">${esc(CLASS_FR[c])}</option>`).join("");
  clsSel.addEventListener("change", () => { fillSpecs(clsSel.value); rerender(); });
  try {
    const saved = localStorage.getItem("wf_profile");
    setProfile(saved && PROFILES[saved] ? saved : ORDER[0]);
    const lvl = localStorage.getItem("wf_lvl"); if (lvl) $("#maxlvl").value = lvl;
    const code = localStorage.getItem("wf_export"); if (code) $("#exportCode").value = code;
    const tab = localStorage.getItem("wf_tab"); if (tab && tab !== "ah") document.querySelector(`.tab[data-tab="${tab}"]`)?.click();
  } catch { /* */ }
  SLOTS.forEach((s, i) => { const o = document.createElement("option"); o.value = String(i); o.textContent = s.name; $("#slotFilter").appendChild(o); });

  try { if (!localStorage.getItem("wf_onboarded") && !localStorage.getItem("wf_export")) $("#onboard").hidden = false; } catch { /* */ }
  try { await loadData(); } catch (e) {
    $("#status").innerHTML = `Impossible de charger les données (${esc(e.message)}). <button type="button" class="btn ghost" onclick="location.reload()">Réessayer</button>`;
    return;
  }
  ["#profile", "#race", "#maxlvl", "#onlyUsable", "#onlyLive", "#hideBop", "#minQuality", "#slotFilter", "#srcFilter", "#sortBy", "#searchUsable", "#searchLive", "#useEffects"].forEach((s) => $(s)?.addEventListener("change", rerender));
  let t; $("#q").addEventListener("input", () => { clearTimeout(t); t = setTimeout(renderSearch, 200); });
  $("#analyze").addEventListener("click", analyze);
  $("#paste")?.addEventListener("click", async () => {
    try { $("#exportCode").value = (await navigator.clipboard.readText()).trim(); analyze(); } catch { $("#exportCode").focus(); }
  });
  rerender();
  if ($("#exportCode").value.trim()) { analyze.silent = analyze.keep = true; analyze(); analyze.silent = analyze.keep = false; }
  if (typeof guildInit === "function") guildInit();
  if (typeof dungeonsInit === "function") dungeonsInit();
}
main();
