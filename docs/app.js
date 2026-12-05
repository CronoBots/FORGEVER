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
  HUNTER: [0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18], ROGUE: [2, 3, 4, 7, 13, 15, 16, 18],
  PRIEST: [4, 10, 15, 19], SHAMAN: [0, 1, 4, 5, 10, 13, 15], MAGE: [7, 10, 15, 19],
  WARLOCK: [7, 10, 15, 19], DRUID: [4, 5, 10, 13, 15],
};
const DUAL_WIELD = new Set(["WARRIOR", "ROGUE", "HUNTER", "SHAMAN"]);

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

let PROFILES = null, ORDER = [], ITEMS = [], BY_ID = new Map(), BY_TYPE = new Map(), ENCHANTS = [], ENCH_BY_EFFECT = new Map();
const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const fmt = (n, d = 1) => Number(n).toLocaleString("fr", { minimumFractionDigits: d, maximumFractionDigits: d });

async function rest(path, from = 0, to = 999) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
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

async function loadData() {
  const cols = "id,name_fr,name_en,quality,item_level,required_level,item_class,item_subclass,subclass_name,inventory_type,binding,stats,armor,weapon_dps,weapon_speed,spells,allowed_classes,detail_at,avail_phase,available_from,sources,icon";
  const [rows, ench, sync] = await Promise.all([
    restAll(`wf_items_v?select=${cols}&avail_phase=not.is.null&order=id`),
    restAll("wf_enchants?select=effect_id,spell_id,name_fr,name_en,slot_type,extra_types,enchant_type,stats,phase,sources,icon&order=effect_id"),
    rest("wf_sync?select=id,last_run_at"),
  ]);
  for (const r of rows) {
    r.name_fr = r.name_fr || r.name_en || `Objet #${r.id}`;
    r.live = isLive(r);
    if (!BY_TYPE.has(r.inventory_type)) BY_TYPE.set(r.inventory_type, []);
    BY_TYPE.get(r.inventory_type).push(r);
  }
  ITEMS = rows;
  BY_ID = new Map(rows.map((r) => [r.id, r]));
  ENCHANTS = ench.map((e) => ({ ...e, name: cleanEnchantName(e.name_fr || e.name_en) }));
  for (const e of ENCHANTS) if (!ENCH_BY_EFFECT.has(e.effect_id)) ENCH_BY_EFFECT.set(e.effect_id, e);
  const live = rows.filter((r) => r.live).length, soon = rows.filter(isUpcoming).length;
  $("#status").innerHTML = `<span><b>${live.toLocaleString("fr")}</b> objets disponibles en jeu aujourd'hui` +
    (soon ? ` · ${soon.toLocaleString("fr")} annoncés (raids du 9 déc.)` : "") + ` · ${ENCHANTS.filter((e) => e.phase === 1).length} enchantements</span>`;
  const last = sync.rows.map((s) => s.last_run_at).filter(Boolean).sort().pop();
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

const TODAY = new Date().toISOString().slice(0, 10);
// Disponible en jeu : phase 1 WoWSims et, pour le contenu annoncé, date d'ouverture atteinte.
function isLive(it) { return it.avail_phase === 1 && (!it.available_from || it.available_from <= TODAY); }
function isUpcoming(it) { return it.avail_phase === 1 && it.available_from && it.available_from > TODAY; }
const SRC_LABEL = { drop: "Butin", quest: "Quête", vendor: "Vendu par", craft: "Artisanat", rep: "Réputation", pvp: "JcJ" };
function sourceLine(it, max = 2) {
  const src = (it.sources || []).slice(0, max).map((x) => {
    const what = [x.n, x.l, x.z && x.z !== x.n ? x.z : null].filter(Boolean).join(" · ");
    return `${SRC_LABEL[x.t] || x.t}${what ? " : " + what : ""}`;
  });
  return src.join(" — ") || (it.avail_phase ? "Source non répertoriée (butin du monde ?)" : "");
}
function fmtDate(d) { return new Date(d + "T12:00:00").toLocaleDateString("fr", { day: "numeric", month: "long" }); }

function profile() { return PROFILES[$("#profile").value] || PROFILES.GENERIC; }
function profileClass() { return profile().cls; }

function weightsFor(profKey) {
  const p = PROFILES[profKey];
  const w = { ...p.w };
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
  const ck = `${profKey}|${item.id}|${slotId === 17 ? 17 : 0}`;
  if (SCORE_CACHE.has(ck)) return SCORE_CACHE.get(ck);
  const p = PROFILES[profKey];
  let s = scoreStats(item.stats, profKey);
  if (item.weapon_dps && p.w.DPS) {
    const ranged = ["RANGED", "RANGEDRIGHT", "THROWN"].includes(item.inventory_type);
    let w = p.w.DPS * ((p.dps === "ranged") === ranged ? 1 : 0.1);
    if (slotId === 17) w *= 0.5;
    s += w * Number(item.weapon_dps);
  }
  SCORE_CACHE.set(ck, s);
  return s;
}

function canUse(item, cls) {
  if (!cls) return true;
  if (item.allowed_classes?.length && !item.allowed_classes.includes(CLASS_IDS[cls])) return false;
  if (item.item_class === 4) return (ARMOR_OK[cls] || []).includes(item.item_subclass);
  if (item.item_class === 2) return (WEAPON_OK[cls] || []).includes(item.item_subclass);
  return true;
}

function fitsSlot(item, slot, cls) {
  if (!slot.types.includes(item.inventory_type)) return false;
  if (slot.id === 17 && item.inventory_type === "WEAPON" && !DUAL_WIELD.has(cls)) return false;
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

function statLine(item) {
  const parts = Object.entries(normStats(item.stats)).map(([k, v]) => `+${v} ${STAT_FR[k] || k.toLowerCase().replace(/_/g, " ")}`);
  if (item.armor) parts.unshift(`${item.armor} armure`);
  if (item.weapon_dps) parts.unshift(`${fmt(item.weapon_dps)} DPS (${fmt(item.weapon_speed, 2)})`);
  return parts.join(" · ");
}

function iconHtml(item, size = "") {
  const q = esc(item?.quality || "COMMON");
  return item?.icon
    ? `<img class="ico ${size} b-${q}" src="${ICON(item.icon)}" alt="" loading="lazy" decoding="async">`
    : `<span class="ico ${size} b-${q} ph"></span>`;
}

function itemHtml(item, score, opts = {}) {
  const sp = (item.spells || []).length ? `<div class="spells">${item.spells.map(esc).join("<br>")}</div>` : "";
  const badge = isUpcoming(item) ? `<span class="badge soon">dès le ${esc(fmtDate(item.available_from))}</span>`
    : !item.live ? `<span class="badge off">pas encore en jeu</span>` : "";
  const src = sourceLine(item);
  const gain = opts.gain != null ? `<div class="gain ${opts.gain >= 0 ? "up" : "down"}">${opts.gain >= 0 ? "+" : ""}${fmt(opts.gain)}${opts.pct != null ? ` <small>(${opts.pct >= 0 ? "+" : ""}${fmt(opts.pct, 0)} %)</small>` : ""}</div>` : "";
  return `<div class="item">
    ${iconHtml(item)}
    <div class="body">
      <div class="name q-${esc(item.quality)}">${esc(item.name_fr)} ${badge}</div>
      <div class="meta">iLvl <b>${item.item_level ?? "?"}</b> · niv. ${item.required_level || 1} · ${esc(subclassName(item))}${item.binding === "ON_ACQUIRE" ? " · lié quand ramassé" : ""}</div>
      <div class="stats">${esc(statLine(item)) || "Aucune stat"}</div>${sp}
      ${src ? `<div class="src">${esc(src)}</div>` : ""}
    </div>
    <div class="score">${fmt(score)}${gain}</div>
  </div>`;
}

function candidates(slot, opts) {
  const cls = profileClass(), lvl = Number($("#maxlvl").value) || 60, key = $("#profile").value;
  const pool = slot.types.flatMap((t) => BY_TYPE.get(t) || []);
  return pool.filter((it) => fitsSlot(it, slot, cls) && (it.required_level ?? 0) <= lvl
      && (!opts.live || it.live) && (!opts.usable || canUse(it, cls))
      && (QUALITY_RANK[it.quality] ?? 0) >= (opts.minQ ?? 0)
      && (!opts.hideBop || it.binding !== "ON_ACQUIRE"))
    .map((it) => ({ it, s: scoreItem(it, key, slot.id) }))
    .filter((x) => x.s > 0)
    .sort((a, b) => b.s - a.s);
}

function renderBest() {
  const opts = { usable: $("#onlyUsable").checked, hideBop: $("#hideBop").checked, minQ: Number($("#minQuality").value), live: $("#onlyLive").checked };
  const key = $("#profile").value;
  $("#bestList").innerHTML = SLOTS.map((slot) => {
    const list = candidates(slot, opts).slice(0, slot.pair ? 4 : 3);
    const body = list.length ? list.map((x) => itemHtml(x.it, x.s)).join("") : `<div class="meta">Rien de pertinent pour cette spé.</div>`;
    return `<details class="slot" open><summary><h3>${slot.name}</h3></summary>${body}${enchantHtml(slot.id, key, list[0]?.it)}</details>`;
  }).join("");
}

function renderSearch() {
  const q = $("#q").value.trim().toLowerCase();
  const slotIdx = $("#slotFilter").value;
  const cls = profileClass(), key = $("#profile").value;
  if (q.length < 2 && slotIdx === "") { $("#searchResults").innerHTML = `<p class="meta">Tape au moins 2 lettres ou choisis un emplacement.</p>`; return; }
  const slot = slotIdx === "" ? null : SLOTS[Number(slotIdx)];
  const rows = ITEMS.filter((it) => (!q || it.name_fr.toLowerCase().includes(q) || (it.name_en || "").toLowerCase().includes(q))
      && (!slot || fitsSlot(it, slot, cls)) && (!$("#searchUsable").checked || canUse(it, cls))
      && (!$("#searchLive").checked || it.live))
    .map((it) => ({ it, s: scoreItem(it, key, slot?.id) }))
    .sort((a, b) => b.s - a.s).slice(0, 60);
  $("#searchResults").innerHTML = rows.length
    ? `<div class="slot">${rows.map((x) => itemHtml(x.it, x.s)).join("")}</div>`
    : `<p class="meta">Aucun objet trouvé.</p>`;
}

// ---------- Mon personnage ----------
function parseExport(code) {
  const parts = code.trim().split("|");
  if (parts[0] !== "WFO1" || parts.length < 6) throw new Error("Code invalide : il doit commencer par WFO1|");
  const [, cls, prof, level, name, eqStr, bagStr = ""] = parts;
  const equipped = {}, enchants = {};
  for (const pair of eqStr.split(",").filter(Boolean)) {
    const [slot, id, ench] = pair.split(":").map(Number);
    if (slot && id) { equipped[slot] = id; if (ench) enchants[slot] = ench; }
  }
  const bags = bagStr.split(",").map(Number).filter(Boolean);
  return { cls, prof, level: Number(level) || 60, name, equipped, enchants, bags };
}

const SLOT_TO_SEARCH = { 1: 0, 2: 1, 3: 2, 15: 3, 5: 4, 9: 5, 10: 6, 6: 7, 7: 8, 8: 9, 11: 10, 12: 10, 13: 11, 14: 11, 16: 13, 17: 14, 18: 15 };
const NO_ENCHANT_SLOTS = new Set([2, 6, 11, 12, 13, 14]);

function analyze() {
  const out = $("#charResult");
  let d;
  try { d = parseExport($("#exportCode").value); } catch (e) { out.innerHTML = `<p class="down">${esc(e.message)}</p>`; return; }
  try { localStorage.setItem("wf_export", $("#exportCode").value.trim()); } catch { /* */ }
  if (PROFILES[d.prof]) $("#profile").value = d.prof;
  $("#maxlvl").value = d.level;
  const key = $("#profile").value;
  const opts = { usable: true, minQ: 0, live: true };
  const p = PROFILES[key];

  let total = 0, ilvlSum = 0, ilvlN = 0, potential = 0;
  const cards = [], top = [], missingEnch = [];
  const usedBag = new Set(), usedDb = new Set();
  const equippedIds = new Set(Object.values(d.equipped));
  for (const slotId of EXPORT_ORDER) {
    const cur = BY_ID.get(d.equipped[slotId]);
    const slotDef = SLOTS[SLOT_TO_SEARCH[slotId]];
    const isTwoHand = slotId === 16 && cur?.inventory_type === "TWOHWEAPON";
    if (slotId === 17 && BY_ID.get(d.equipped[16])?.inventory_type === "TWOHWEAPON") continue;
    const curScore = cur ? scoreItem(cur, key, slotId) : 0;
    total += curScore;
    if (cur?.item_level) { ilvlSum += cur.item_level * (isTwoHand ? 2 : 1); ilvlN += isTwoHand ? 2 : 1; }

    let bagBest = null;
    for (const id of d.bags) {
      const it = BY_ID.get(id);
      if (!it || equippedIds.has(id) || usedBag.has(id) || !fitsSlot(it, slotDef, d.cls)) continue;
      const s = scoreItem(it, key, slotId);
      if (s > curScore + 0.05 && (!bagBest || s > bagBest.s)) bagBest = { it, s };
    }
    if (bagBest) usedBag.add(bagBest.it.id);
    const searchSlot = isTwoHand ? SLOTS[12] : slotDef;
    const dbBest = candidates(searchSlot, opts)
      .filter((x) => x.s > curScore + 0.05 && !equippedIds.has(x.it.id) && !usedDb.has(x.it.id)).slice(0, 3);
    if (dbBest[0] && slotDef.pair) usedDb.add(dbBest[0].it.id);
    if (dbBest[0]) { potential += dbBest[0].s - curScore; if (dbBest[0].s - curScore >= 0.5) top.push({ slotId, cur, x: dbBest[0], gain: dbBest[0].s - curScore }); }

    // enchantement
    let enchLine = "";
    if (!NO_ENCHANT_SLOTS.has(slotId) && cur) {
      const curE = d.enchants[slotId] ? ENCH_BY_EFFECT.get(d.enchants[slotId]) : null;
      const best = bestEnchant(slotId, key, cur);
      const curS = curE ? scoreStats(curE.stats, key) : 0;
      const curProc = curE && PROC_ENCHANTS.includes(curE.effect_id);
      if (!d.enchants[slotId] && best) missingEnch.push(EXPORT_SLOT_NAME[slotId]);
      enchLine = `<div class="ench">✦ ${curE ? `Enchanté : <b>${esc(curE.name)}</b>` : d.enchants[slotId] ? `Enchanté (#${d.enchants[slotId]})` : `<span class="down">Pas d'enchantement</span>`}
        ${curProc ? ` <span class="up">✓ enchantement à effet</span>${best ? `<div class="meta">En stats, le meilleur serait ${esc(best.e.name)} (${esc(enchantStatLine(best.e))}) : à comparer en jeu.</div>` : ""}`
          : best && (!curE || best.s > curS + 0.05) ? ` → conseillé : <b>${esc(best.e.name)}</b> <span class="meta">(${esc(enchantStatLine(best.e))})</span>` : curE ? ` <span class="up">✓</span>` : ""}</div>`;
    }

    if (!cur && !bagBest && !dbBest.length) continue;
    cards.push(`<div class="cslot">
      <div class="chead"><span>${EXPORT_SLOT_NAME[slotId]}${isTwoHand ? " (deux mains)" : ""}</span><span class="score">${fmt(curScore)}</span></div>
      ${cur ? itemHtml(cur, curScore) : `<div class="meta">${d.equipped[slotId] ? `Objet #${d.equipped[slotId]} inconnu des fichiers du jeu` : "Emplacement vide"}</div>`}
      ${enchLine}
      ${bagBest ? `<div class="sub">🎒 Mieux dans tes sacs</div>${itemHtml(bagBest.it, bagBest.s, { gain: bagBest.s - curScore, pct: curScore ? (bagBest.s / curScore - 1) * 100 : null })}` : ""}
      ${dbBest.length ? `<details class="ups"><summary>⬆ ${dbBest.length} amélioration${dbBest.length > 1 ? "s" : ""} à aller chercher</summary>${dbBest.map((x) => itemHtml(x.it, x.s, { gain: x.s - curScore, pct: curScore ? (x.s / curScore - 1) * 100 : null })).join("")}</details>` : `<div class="sub up">✓ Déjà le meilleur objet disponible</div>`}
    </div>`);
  }
  top.sort((a, b) => b.gain - a.gain);
  const avg = ilvlN ? ilvlSum / ilvlN : 0;
  out.innerHTML = `<div class="card summary">
      <h2>${esc(d.name)}</h2>
      <div class="meta">${esc(CLASS_FR[d.cls] || d.cls)} niveau ${d.level} · ${esc(p.name)}</div>
      <div class="kpis">
        <div><span>Score</span><b>${fmt(total, 0)}</b></div>
        <div><span>iLvl moyen</span><b>${fmt(avg, 1)}</b></div>
        <div><span>Gain possible</span><b class="up">+${fmt(potential, 0)}</b></div>
      </div>
      ${missingEnch.length ? `<p class="warn">✦ Sans enchantement : ${missingEnch.map(esc).join(", ")}</p>` : ""}
      ${top.length ? `<h3>Priorités</h3><ol class="prio">${top.slice(0, 5).map((t) => `<li>${iconHtml(t.x.it, "sm")}<span><b>${EXPORT_SLOT_NAME[t.slotId]}</b> : <span class="q-${esc(t.x.it.quality)}">${esc(t.x.it.name_fr)}</span><br><span class="meta">${esc(sourceLine(t.x.it, 1))}</span></span><b class="up">+${fmt(t.gain, 0)}</b></li>`).join("")}</ol>` : ""}
    </div>
    ${cards.join("")}`;
}

// ---------- Interface ----------
function setupTabs() {
  document.querySelectorAll(".tab").forEach((b) => b.addEventListener("click", () => {
    document.querySelectorAll(".tab").forEach((x) => x.classList.toggle("active", x === b));
    document.querySelectorAll(".panel").forEach((p) => p.classList.toggle("active", p.id === "tab-" + b.dataset.tab));
    try { localStorage.setItem("wf_tab", b.dataset.tab); } catch { /* */ }
    scrollTo({ top: 0, behavior: "smooth" });
  }));
}

function syncTopHeight() {
  document.documentElement.style.setProperty("--top-h", document.querySelector(".top").offsetHeight + "px");
}

let renderTimer;
function rerender() {
  try { localStorage.setItem("wf_profile", $("#profile").value); localStorage.setItem("wf_lvl", $("#maxlvl").value); } catch { /* */ }
  clearTimeout(renderTimer);
  renderTimer = setTimeout(() => {
    renderBest(); renderSearch();
    if ($("#charResult").innerHTML && $("#exportCode").value.trim()) analyze();
  }, 30);
}

async function main() {
  setupTabs();
  syncTopHeight();
  addEventListener("resize", syncTopHeight);
  const pj = await fetch("profiles.json").then((r) => r.json());
  PROFILES = pj.profiles; ORDER = pj.order;
  const sel = $("#profile");
  let lastCls = null, group = null;
  for (const k of ORDER) {
    const p = PROFILES[k];
    if (p.cls !== lastCls) { group = document.createElement("optgroup"); group.label = CLASS_FR[p.cls] || "Autre"; sel.appendChild(group); lastCls = p.cls; }
    const o = document.createElement("option"); o.value = k; o.textContent = p.name; group.appendChild(o);
  }
  try {
    const saved = localStorage.getItem("wf_profile"); if (saved && PROFILES[saved]) sel.value = saved;
    const lvl = localStorage.getItem("wf_lvl"); if (lvl) $("#maxlvl").value = lvl;
    const code = localStorage.getItem("wf_export"); if (code) $("#exportCode").value = code;
    const tab = localStorage.getItem("wf_tab"); if (tab) document.querySelector(`.tab[data-tab="${tab}"]`)?.click();
  } catch { /* */ }
  SLOTS.forEach((s, i) => { const o = document.createElement("option"); o.value = String(i); o.textContent = s.name; $("#slotFilter").appendChild(o); });

  try { await loadData(); } catch (e) { $("#status").textContent = "Impossible de charger les données : " + e.message; return; }
  ["#profile", "#maxlvl", "#onlyUsable", "#onlyLive", "#hideBop", "#minQuality", "#slotFilter", "#searchUsable", "#searchLive"].forEach((s) => $(s).addEventListener("change", rerender));
  let t; $("#q").addEventListener("input", () => { clearTimeout(t); t = setTimeout(renderSearch, 200); });
  $("#analyze").addEventListener("click", analyze);
  $("#paste")?.addEventListener("click", async () => {
    try { $("#exportCode").value = (await navigator.clipboard.readText()).trim(); analyze(); } catch { $("#exportCode").focus(); }
  });
  rerender();
  if ($("#exportCode").value.trim()) analyze();
}
main();
