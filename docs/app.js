"use strict";
// WOWFOREVER — site compagnon. Données : table wf_items (API Blizzard, static-forever-eu) dans Supabase.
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
const EXPORT_SLOT_NAME = { 1: "Tête", 2: "Cou", 3: "Épaules", 5: "Torse", 6: "Taille", 7: "Jambes", 8: "Pieds", 9: "Poignets", 10: "Mains", 11: "Doigt 1", 12: "Doigt 2", 13: "Bijou 1", 14: "Bijou 2", 15: "Dos", 16: "Main droite", 17: "Main gauche", 18: "Distance" };
const QUALITY_RANK = { POOR: 0, COMMON: 1, UNCOMMON: 2, RARE: 3, EPIC: 4, LEGENDARY: 5, ARTIFACT: 6, HEIRLOOM: 7 };

let PROFILES = null, ORDER = [], ITEMS = [], BY_ID = new Map();
const $ = (s) => document.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

async function rest(path, from = 0, to = 999) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    headers: { apikey: SUPABASE_KEY, Range: `${from}-${to}`, Prefer: "count=exact" },
  });
  if (!r.ok) throw new Error(`${r.status} ${await r.text()}`);
  const total = Number((r.headers.get("content-range") || "").split("/")[1]) || null;
  return { rows: await r.json(), total };
}

async function loadItems() {
  const cols = "id,name_fr,name_en,quality,item_level,required_level,item_class,item_subclass,subclass_name,inventory_type,binding,stats,armor,weapon_dps,weapon_speed,spells,allowed_classes,detail_at,avail_phase,available_from,sources,from_game_files";
  const base = `wf_items_v?select=${cols}&avail_phase=not.is.null&order=id`;
  const first = await rest(base, 0, 999);
  let rows = first.rows;
  const total = first.total ?? rows.length;
  const pages = [];
  for (let from = 1000; from < total; from += 1000) pages.push(rest(base, from, from + 999));
  for (const p of await Promise.all(pages)) rows = rows.concat(p.rows);
  for (const r of rows) r.name_fr = r.name_fr || r.name_en || `Objet #${r.id}`;
  ITEMS = rows;
  BY_ID = new Map(rows.map((r) => [r.id, r]));
  const detailed = rows.filter((r) => r.detail_at).length;
  const live = rows.filter(isLive).length, soon = rows.filter(isUpcoming).length;
  const { rows: sync } = await rest("wf_sync?select=last_run_at,last_message,api_namespace");
  const s = sync[0] || {};
  $("#status").textContent = `${live.toLocaleString("fr")} objets disponibles en jeu aujourd'hui` +
    (soon ? `, ${soon.toLocaleString("fr")} annoncés (raids)` : "") +
    ` (fichiers du jeu WoW Forever).`;
  $("#syncInfo").textContent = s.last_run_at ? `Dernière synchro : ${new Date(s.last_run_at).toLocaleString("fr")}.` : "";
}

const TODAY = new Date().toISOString().slice(0, 10);
// Disponible en jeu : phase 1 WoWSims et, pour le contenu annoncé, date d'ouverture atteinte.
function isLive(it) { return it.avail_phase === 1 && (!it.available_from || it.available_from <= TODAY); }
function isUpcoming(it) { return it.avail_phase === 1 && it.available_from && it.available_from > TODAY; }
const SRC_LABEL = { drop: "Butin", quest: "Quête", vendor: "Vendu par", craft: "Artisanat", rep: "Réputation", pvp: "JcJ" };
function sourceLine(it) {
  const src = (it.sources || []).slice(0, 2).map((x) => {
    const what = [x.n, x.l, x.z && x.z !== x.n ? x.z : null].filter(Boolean).join(" · ");
    return `${SRC_LABEL[x.t] || x.t}${what ? " : " + what : ""}`;
  });
  return src.join(" — ") || (it.avail_phase ? "Source non répertoriée (butin du monde ?)" : "");
}
function fmtDate(d) { return new Date(d + "T12:00:00").toLocaleDateString("fr", { day: "numeric", month: "long" }); }

function profile() { return PROFILES[$("#profile").value] || PROFILES.GENERIC; }
function profileClass() { return profile().cls; }

function mappedStats(item, profKey) {
  const out = {}, unknown = {};
  const schools = SCHOOLS[profKey] || [];
  const st = { ...(item.stats || {}) };
  // Les fichiers du jeu inscrivent la puissance d'attaque en mêlée ET à distance : ne la compter qu'une fois.
  if (st.ATTACK_POWER && st.ATTACK_POWER === st.RANGED_ATTACK_POWER) delete st.RANGED_ATTACK_POWER;
  for (const [k, v] of Object.entries(st)) {
    let key = STAT_MAP[k];
    const m = k.match(/^BONUS_STAT_(\w+)_DAMAGE_DONE$/);
    if (!key && m && m[1] !== "SPELL") key = schools.includes(m[1]) ? "SPDMG" : null;
    if (key) out[key] = (out[key] || 0) + v; else unknown[k] = v;
  }
  return { out, unknown };
}

function scoreItem(item, profKey, slotId) {
  const p = PROFILES[profKey];
  if (p.cls === "DRUID" && p.w.AP && p.w.FAP === undefined) p.w.FAP = p.w.AP; // PA farouche = PA en forme de chat/ours
  const { out } = mappedStats(item, profKey);
  let s = 0;
  for (const [k, v] of Object.entries(out)) {
    let w = p.w[k] || 0;
    if (!w) continue;
    if (RATING_PER_PCT[k]) w /= RATING_PER_PCT[k];
    s += w * v;
  }
  if (item.weapon_dps && p.w.DPS) {
    const ranged = ["RANGED", "RANGEDRIGHT", "THROWN"].includes(item.inventory_type);
    let w = p.w.DPS * ((p.dps === "ranged") === ranged ? 1 : 0.1);
    if (slotId === 17) w *= 0.5;
    s += w * Number(item.weapon_dps);
  }
  return s;
}

function canUse(item, cls) {
  if (!cls) return true;
  if (item.allowed_classes?.length && !item.allowed_classes.includes(CLASS_IDS[cls])) return false;
  if (item.item_class === 4) return (ARMOR_OK[cls] || []).includes(item.item_subclass);
  if (item.item_class === 2) {
    if (!(WEAPON_OK[cls] || []).includes(item.item_subclass)) return false;
    return true;
  }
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

const SUBCLASS_FR = {
  "4:0": "Divers", "4:1": "Tissu", "4:2": "Cuir", "4:3": "Mailles", "4:4": "Plaques", "4:6": "Bouclier",
  "4:7": "Libram", "4:8": "Idole", "4:9": "Totem", "2:0": "Hache", "2:1": "Hache à deux mains", "2:2": "Arc",
  "2:3": "Arme à feu", "2:4": "Masse", "2:5": "Masse à deux mains", "2:6": "Arme d'hast", "2:7": "Épée",
  "2:8": "Épée à deux mains", "2:10": "Bâton", "2:13": "Arme de pugilat", "2:15": "Dague", "2:16": "Armes de jet",
  "2:18": "Arbalète", "2:19": "Baguette",
};
function subclassName(it) { return it.subclass_name || SUBCLASS_FR[`${it.item_class}:${it.item_subclass}`] || ""; }

function statLine(item) {
  const st = { ...(item.stats || {}) };
  if (st.ATTACK_POWER && st.ATTACK_POWER === st.RANGED_ATTACK_POWER) delete st.RANGED_ATTACK_POWER;
  const parts = Object.entries(st).map(([k, v]) => `+${v} ${STAT_FR[k] || k.toLowerCase().replace(/_/g, " ")}`);
  if (item.armor) parts.unshift(`${item.armor} armure`);
  if (item.weapon_dps) parts.unshift(`${Number(item.weapon_dps).toFixed(1)} DPS (${Number(item.weapon_speed).toFixed(2)})`);
  return parts.join(" · ");
}

function itemHtml(item, score, extra = "") {
  const sp = (item.spells || []).length ? `<div class="spells">${item.spells.map(esc).join("<br>")}</div>` : "";
  const badge = isUpcoming(item) ? `<span class="badge soon">dès le ${esc(fmtDate(item.available_from))}</span>`
    : !isLive(item) ? `<span class="badge off">pas encore en jeu</span>` : "";
  const src = sourceLine(item);
  return `<div class="item">
    <div>
      <div class="name q-${esc(item.quality)}">${esc(item.name_fr)} ${badge}</div>
      ${src ? `<div class="src">${esc(src)}</div>` : ""}
      <div class="meta">Niv. ${item.required_level ?? "?"} · iLvl ${item.item_level ?? "?"} · ${esc(subclassName(item))}${item.binding === "ON_ACQUIRE" ? " · lié quand ramassé" : ""}</div>
      <div class="stats">${esc(statLine(item)) || (item.detail_at ? "Aucune stat" : "Stats en cours de synchro…")}</div>${sp}
    </div>
    <div class="score">${score.toFixed(1)}${extra}</div>
  </div>`;
}

function candidates(slot, opts) {
  const cls = profileClass(), lvl = Number($("#maxlvl").value) || 60, key = $("#profile").value;
  return ITEMS.filter((it) => it.detail_at && fitsSlot(it, slot, cls) && (it.required_level ?? 0) <= lvl
      && (!opts.live || isLive(it))
      && (!opts.usable || canUse(it, cls)) && (QUALITY_RANK[it.quality] ?? 0) >= (opts.minQ ?? 0)
      && (!opts.hideBop || it.binding !== "ON_ACQUIRE"))
    .map((it) => ({ it, s: scoreItem(it, key, slot.id) }))
    .filter((x) => x.s > 0)
    .sort((a, b) => b.s - a.s);
}

function renderBest() {
  const opts = { usable: $("#onlyUsable").checked, hideBop: $("#hideBop").checked, minQ: Number($("#minQuality").value), live: $("#onlyLive").checked };
  const html = SLOTS.map((slot) => {
    const list = candidates(slot, opts).slice(0, slot.pair ? 6 : 5);
    const body = list.length ? list.map((x) => itemHtml(x.it, x.s)).join("") : `<div class="meta">Rien de pertinent pour cette spé.</div>`;
    return `<div class="slot"><h3>${slot.name}</h3>${body}</div>`;
  }).join("");
  $("#bestList").innerHTML = html;
}

function renderSearch() {
  const q = $("#q").value.trim().toLowerCase();
  const slotIdx = $("#slotFilter").value;
  const cls = profileClass(), key = $("#profile").value;
  if (q.length < 2 && slotIdx === "") { $("#searchResults").innerHTML = `<p class="meta">Tape au moins 2 lettres ou choisis un emplacement.</p>`; return; }
  const slot = slotIdx === "" ? null : SLOTS[Number(slotIdx)];
  const rows = ITEMS.filter((it) => (!q || (it.name_fr || "").toLowerCase().includes(q))
      && (!slot || fitsSlot(it, slot, cls)) && (!$("#searchUsable").checked || canUse(it, cls))
      && (!$("#searchLive").checked || isLive(it)))
    .map((it) => ({ it, s: scoreItem(it, key, slot?.id) }))
    .sort((a, b) => b.s - a.s).slice(0, 80);
  $("#searchResults").innerHTML = rows.length
    ? `<div class="slot">${rows.map((x) => itemHtml(x.it, x.s)).join("")}</div>`
    : `<p class="meta">Aucun objet trouvé.</p>`;
}

function parseExport(code) {
  const parts = code.trim().split("|");
  if (parts[0] !== "WFO1" || parts.length < 6) throw new Error("Code invalide : il doit commencer par WFO1|");
  const [, cls, prof, level, name, eqStr, bagStr = ""] = parts;
  const equipped = {};
  for (const pair of eqStr.split(",").filter(Boolean)) {
    const [slot, id] = pair.split(":").map(Number);
    if (slot && id) equipped[slot] = id;
  }
  const bags = bagStr.split(",").map(Number).filter(Boolean);
  return { cls, prof, level: Number(level) || 60, name, equipped, bags };
}

const SLOT_TO_SEARCH = { 1: 0, 2: 1, 3: 2, 15: 3, 5: 4, 9: 5, 10: 6, 6: 7, 7: 8, 8: 9, 11: 10, 12: 10, 13: 11, 14: 11, 16: 13, 17: 14, 18: 15 };

function analyze() {
  const out = $("#charResult");
  let d;
  try { d = parseExport($("#exportCode").value); } catch (e) { out.innerHTML = `<p class="down">${esc(e.message)}</p>`; return; }
  if (PROFILES[d.prof]) $("#profile").value = d.prof;
  $("#maxlvl").value = d.level;
  const key = $("#profile").value;
  const opts = { usable: true, minQ: 0, live: true };

  let total = 0;
  const rows = [];
  const usedBag = new Set();
  for (const slotId of Object.keys(EXPORT_SLOT_NAME).map(Number)) {
    const cur = BY_ID.get(d.equipped[slotId]);
    const slotDef = SLOTS[SLOT_TO_SEARCH[slotId]];
    const isTwoHand = slotId === 16 && cur?.inventory_type === "TWOHWEAPON";
    const scoreSlot = slotId;
    const curScore = cur ? scoreItem(cur, key, scoreSlot) : 0;
    total += curScore;
    // meilleur candidat dans les sacs
    let bagBest = null;
    for (const id of d.bags) {
      const it = BY_ID.get(id);
      if (!it || !fitsSlot(it, slotDef, d.cls)) continue;
      if (Object.values(d.equipped).includes(id) || usedBag.has(id)) continue;
      const s = scoreItem(it, key, scoreSlot);
      if (s > curScore + 0.05 && (!bagBest || s > bagBest.s)) bagBest = { it, s };
    }
    if (bagBest) usedBag.add(bagBest.it.id);
    // meilleures améliorations dans la base
    const searchSlot = isTwoHand ? SLOTS[12] : slotDef;
    const dbBest = candidates(searchSlot, opts).filter((x) => x.s > curScore + 0.05 && !Object.values(d.equipped).includes(x.it.id)).slice(0, 3);
    if (!cur && !bagBest && !dbBest.length) continue; // emplacement vide sans suggestion : inutile de l'afficher
    rows.push(`<tr>
      <td><b>${EXPORT_SLOT_NAME[slotId]}</b> <span class="score">${curScore.toFixed(1)}</span></td>
      <td data-label="Porté">${cur ? `<span class="q-${esc(cur.quality)}">${esc(cur.name_fr)}</span><div class="meta">${esc(statLine(cur))}</div>` : `<span class="meta">${d.equipped[slotId] ? "Objet #" + d.equipped[slotId] + " (pas encore synchronisé)" : "vide"}</span>`}</td>
      <td data-label="Mieux dans tes sacs">${bagBest ? `<span class="q-${esc(bagBest.it.quality)}">${esc(bagBest.it.name_fr)}</span> <span class="up">+${(bagBest.s - curScore).toFixed(1)}</span>` : `<span class="meta">—</span>`}</td>
      <td data-label="Améliorations à aller chercher">${dbBest.length ? dbBest.map((x) => `<div><span class="q-${esc(x.it.quality)}">${esc(x.it.name_fr)}</span> <span class="up">+${(x.s - curScore).toFixed(1)}</span> <span class="meta">niv. ${x.it.required_level}</span></div>`).join("") : `<span class="meta">${cur ? "Déjà au top" : "—"}</span>`}</td>
    </tr>`);
  }
  const hit = Object.values(d.equipped).reduce((a, id) => a + ((BY_ID.get(id)?.stats || {}).HIT_RATING || 0), 0);
  const p = PROFILES[key];
  out.innerHTML = `<div class="card">
    <h2>${esc(d.name)} — ${esc(CLASS_FR[d.cls] || d.cls)} niveau ${d.level} — ${esc(p.name)}</h2>
    <p class="meta">Score total de l'équipement : <b>${total.toFixed(1)}</b> · Toucher sur l'équipement : ${hit} (${(hit / RATING_PER_PCT.HIT).toFixed(1)} %, hors talents)</p>
    <table class="char-table"><thead><tr><th>Emplacement · score</th><th>Porté</th><th>Mieux dans tes sacs</th><th>Améliorations à aller chercher</th></tr></thead>
    <tbody>${rows.join("")}</tbody></table>
  </div>`;
}

function setupTabs() {
  document.querySelectorAll(".tab").forEach((b) => b.addEventListener("click", () => {
    document.querySelectorAll(".tab").forEach((x) => x.classList.toggle("active", x === b));
    document.querySelectorAll(".panel").forEach((p) => p.classList.toggle("active", p.id === "tab-" + b.dataset.tab));
    scrollTo({ top: 0, behavior: "smooth" });
  }));
}

function rerender() {
  try { localStorage.setItem("wf_profile", $("#profile").value); localStorage.setItem("wf_lvl", $("#maxlvl").value); } catch { /* stockage indisponible */ }
  renderBest(); renderSearch();
}

function syncTopHeight() {
  document.documentElement.style.setProperty("--top-h", document.querySelector(".top").offsetHeight + "px");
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
  } catch { /* */ }
  SLOTS.forEach((s, i) => { const o = document.createElement("option"); o.value = String(i); o.textContent = s.name; $("#slotFilter").appendChild(o); });

  try { await loadItems(); } catch (e) { $("#status").textContent = "Impossible de charger la base d'objets : " + e.message; return; }
  ["#profile", "#maxlvl", "#onlyUsable", "#onlyLive", "#hideBop", "#minQuality", "#slotFilter", "#searchUsable", "#searchLive"].forEach((s) => $(s).addEventListener("change", rerender));
  let t; $("#q").addEventListener("input", () => { clearTimeout(t); t = setTimeout(renderSearch, 200); });
  $("#analyze").addEventListener("click", analyze);
  rerender();
}
main();
