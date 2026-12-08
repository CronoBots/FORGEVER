// WOWFOREVER — passerelle de guilde : hub partagé (export de l'addon publié par un officier, lisible par tous les membres),
// fiches joueurs, sorties et composition, conseil de loot calculé avec le moteur de score, artisanat et commandes,
// disponibilités, accès, mur de la guilde. S'appuie sur app.js (données des objets, score, mannequin, fiches).
"use strict";

const GUILD_FN = `${SUPABASE_URL}/functions/v1/wowforever-guild`;
const GCLASS = {
  WARRIOR: ["Guerrier", "#C69B6D"], PALADIN: ["Paladin", "#F48CBA"], HUNTER: ["Chasseur", "#AAD372"], ROGUE: ["Voleur", "#FFF468"],
  PRIEST: ["Prêtre", "#FFFFFF"], SHAMAN: ["Chaman", "#0070DD"], MAGE: ["Mage", "#3FC7EB"], WARLOCK: ["Démoniste", "#8788EE"], DRUID: ["Druide", "#FF7C0A"],
};
const GROLE = { T: "🛡 Tank", H: "✚ Soigneur", D: "⚔ DPS" };
const GDAYS = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"];
const GSLOTS = [["Matin", "8h–12h"], ["Après-midi", "13h–18h"], ["Soirée", "19h–24h"]];
// Même ordre que ns.ATTUNEMENTS dans l'addon (Guild.lua)
const GATT = [
  { key: "brd", name: "Clé ombreforge (Profondeurs de Rochenoire)" }, { key: "dm", name: "Clé en croissant (Hache-tripes)" },
  { key: "strat", name: "Clé de la ville (Stratholme)" }, { key: "scholo", name: "Clé squelette (Scholomance)" },
  { key: "ubrs", name: "Sceau d'ascension (Pic Rochenoire sup.)" }, { key: "mc", name: "Harmonisation au Cœur du Magma", raid: true },
  { key: "ony", name: "Amulette Feudrake (Onyxia)", raid: true }, { key: "bwl", name: "Repaire de l'Aile noire", raid: true },
  { key: "naxx", name: "Naxxramas", raid: true },
];
// Accès demandé par une sortie, d'après son nom
const RAID_ATT = [[/\b(mc|magma|coeur|cœur)\b/i, "mc"], [/\bony/i, "ony"], [/\b(bwl|aile ?noire|blackwing)\b/i, "bwl"], [/\bnaxx/i, "naxx"],
  [/\b(ubrs|pic|brs)\b/i, "ubrs"], [/\bstrat/i, "strat"], [/\bscholo/i, "scholo"], [/\b(brd|rochenoire|profondeurs)\b/i, "brd"], [/\b(dm|hache)/i, "dm"]];
// Instances de raid (identifiants de zone Blizzard)
const RAID_ZONES = new Set([2717, 2677, 3428, 3429, 3456, 2159, 1977]);
const GEAR_TO_CFG = EXPORT_TO_CFG; // emplacement d'inventaire -> clé du mannequin
// Race envoyée par l'addon (nom interne du jeu) -> identifiant Blizzard
const RACE_TOKEN = { Human: 1, Orc: 2, Dwarf: 3, NightElf: 4, Scourge: 5, Undead: 5, Tauren: 6, Gnome: 7, Troll: 8 };
function gRace(m) {
  const id = RACE_TOKEN[m.race] || Number(m.race) || [...RACES.values()].find((r) => r.name_fr === m.race)?.id;
  return id ? RACES.get(id) || { id } : null;
}

const GH = {
  slug: null, code: null, role: null, guild: null, raw: null, data: null, history: [], posts: [],
  chars: [], view: "home", q: "", me: null, local: false, loading: false, err: "", lootZone: null, lootMode: "items", recipeNames: new Map(),
  bank: [], bankLog: [], bankMode: "log", ah: [], rares: [],
};
const gshort = (n) => String(n || "").split("-")[0];
const gcls = (c) => GCLASS[c] || [c || "?", "#ccc"];
const ago = (d) => {
  if (!d) return "jamais";
  const s = (Date.now() - new Date(d).getTime()) / 1000;
  if (s < 90) return "à l'instant";
  if (s < 3600) return `il y a ${Math.round(s / 60)} min`;
  if (s < 86400) return `il y a ${Math.round(s / 3600)} h`;
  return `il y a ${Math.round(s / 86400)} j`;
};

// ---------- Lecture de l'export (WFOG1 et WFOG2) ----------
function gParse(text) {
  const lines = String(text || "").trim().split(/\r?\n/);
  const head = lines[0] || "";
  if (!/^WFOG[12]\|/.test(head)) throw new Error("Ce n'est pas un export de guilde : il doit commencer par WFOG2| (en jeu : /wfo guilde → Export).");
  const h = head.split("|");
  const g = { name: (h[1] || "").split("@")[0], realm: h[2] || (h[1] || "").split("@")[1] || "", at: Number(h[3]) || 0, members: {}, events: [] };
  for (const l of lines.slice(1)) {
    const f = l.split(";");
    if (f[0] === "E") {
      g.events.push({ raid: f[1], date: +f[2], by: f[3], note: f[4], id: f[6] || `${f[1]}-${f[2]}`,
        signups: (f[5] || "").split(",").filter(Boolean).map((x) => { const [who, st, role, char] = x.split(":"); return { who, st, role, char: char || who }; }) });
    } else if (f.length >= 12) {
      const gear = {};
      (f[13] || "").split(",").forEach((x, i) => { const [id, ench] = x.split(".").map(Number); if (id) gear[i + 1] = { id, ench: ench || 0 }; });
      const recipes = {};
      (f[16] || "").split("/").filter(Boolean).forEach((x) => { const [p, codes] = x.split("~"); if (p && codes) recipes[p] = codes.split(",").filter((c) => /^[is]\d+$/.test(c)); });
      const [hk, pvpRank] = (f[14] || "").split(".").map(Number);
      g.members[f[0]] = {
        name: f[0], class: f[1], race: f[2], level: +f[3] || 0, spec: f[4], role: f[5] || "D", ilvl: +f[6] || 0, pct: +f[7] || 0,
        main: f[8] || null, att: f[9] || "", avail: f[10] || "", note: f[12] || "",
        profs: (f[11] || "").split(",").filter(Boolean).map((p) => { const [n, r, s] = p.split(":"); return { n, r: +r || 0, s: s || "" }; }),
        gear, hasGear: Object.keys(gear).length > 0, hk: hk || 0, pvpRank: pvpRank || 0,
        steps: (f[15] || "").split(",").map(Number), recipes, rank: f[17] || "", t: +f[18] || 0,
      };
    }
  }
  return g;
}
function gPlayers(g) {
  const by = {};
  for (const m of Object.values(g.members)) {
    const main = m.main && g.members[m.main] ? m.main : m.name;
    (by[main] ||= { main: g.members[main], alts: [] });
    if (main !== m.name) by[main].alts.push(m);
  }
  for (const p of Object.values(by)) p.alts.sort((a, b) => b.level - a.level);
  return Object.values(by).sort((a, b) => b.main.level - a.main.level || b.main.ilvl - a.main.ilvl);
}
// Résumé léger pour l'historique : nom -> [niveau, iLvl, % de l'optimal, accès obtenus]
function gSummary(g) {
  const s = {};
  for (const m of Object.values(g.members)) s[m.name] = [m.level, Math.round(m.ilvl * 10) / 10, Math.round(m.pct), [...m.att].filter((c) => c === "1").length];
  return s;
}

// ---------- Moteur : équipement d'un membre, gains ----------
function gProfileKey(m) {
  const k = Object.keys(PROFILES).find((x) => PROFILES[x].name === m.spec);
  if (k) return k;
  return ORDER.find((x) => PROFILES[x].cls === m.class) || "GENERIC";
}
function gCfg(m) {
  const cfg = {};
  for (const [slot, x] of Object.entries(m.gear || {})) { const k = GEAR_TO_CFG[slot]; if (k) cfg[k] = BY_ID.get(x.id) || null; }
  return cfg;
}
// Meilleur gain de l'objet pour ce personnage (tous les emplacements possibles, bonus d'ensemble compris)
function gGain(m, it, ctx) {
  if (!canUse(it, m.class) || (it.required_level ?? 0) > Math.max(m.level, 60)) return null;
  if (Object.values(ctx.cfg).some((c) => c?.id === it.id)) return null;
  let best = null;
  for (const [k, si] of CFG) {
    const slot = si === null ? MH_SLOT : SLOTS[si];
    if (!fitsSlot(it, slot, m.class, m.level) || !weaponStyleOk(it, k, ctx.key)) continue;
    const t = { ...ctx.cfg, [k]: it };
    if (k === "mh" && it.inventory_type === "TWOHWEAPON") t.oh = null;
    if (k === "oh" && ctx.cfg.mh?.inventory_type === "TWOHWEAPON") continue;
    if (!validCfg(t)) continue;
    const g = withHit(ctx.hit, () => cfgScore(t, ctx.key).score) - ctx.cur;
    if (best === null || g > best.g) best = { g, k, cur: ctx.cfg[k] };
  }
  if (!best) return null;
  best.pct = (best.g / Math.max(1, ctx.cur)) * 100;
  return best;
}
const GCTX = new Map();
// Toucher hors équipement d'un membre : export synchronisé de son personnage (talents et race lus dans le jeu), sinon sa race
function gHit(m) {
  const c = GH.chars.find((x) => x.name === m.name);
  const hp = c ? (c.export.split("|")[8] || "").split("/").map(Number) : [];
  if (hp.length === 3 && hp.every((x) => Number.isFinite(x))) return { melee: hp[0], ranged: hp[1], spell: hp[2], src: "char" };
  const r = RACE_HIT[gRace(m)?.id];
  return r ? { ...r, src: "race" } : { melee: 0, ranged: 0, spell: 0, src: "none" };
}
// Talents d'un membre : 10e champ de l'export synchronisé (répartition, build suivi, % en place)
function gTalentsHtml(m) {
  const c = GH.chars.find((x) => x.name === m.name);
  const f = c ? (c.export.split("|")[9] || "").split(";") : [];
  if (!/^\d+(\/\d+)*$/.test(f[0] || "")) return "";
  return `<h3>🌳 Talents</h3><p><b>${esc(f[0])}</b>${f[1] ? ` · ${esc(f[1])} <span class="meta">(${esc(f[2] || "0")} % en place)</span>` : ""}</p>`;
}
function gCtx(m) {
  if (GCTX.has(m.name)) return GCTX.get(m.name);
  const key = gProfileKey(m), cfg = gCfg(m), hit = gHit(m);
  const ctx = { key, cfg, hit, cur: withHit(hit, () => cfgScore(cfg, key).score) };
  GCTX.set(m.name, ctx);
  return ctx;
}

// ---------- Serveur ----------
// Clé aléatoire de ce navigateur (jamais montrée) : le serveur s'en sert pour reconnaître tes messages
function gDevice() {
  try {
    let d = localStorage.getItem("wf_device");
    if (!/^[0-9a-f]{32}$/.test(d || "")) {
      d = [...crypto.getRandomValues(new Uint8Array(16))].map((x) => x.toString(16).padStart(2, "0")).join("");
      localStorage.setItem("wf_device", d);
    }
    return d;
  } catch { return null; }
}
async function gCall(body) {
  // Ton compte (lien personnel) et ce navigateur : tes messages restent les tiens, quel que soit le personnage choisi
  let account = null;
  try { account = localStorage.getItem("wf_account"); } catch { /* */ }
  const device = gDevice();
  body = { ...(account ? { account } : {}), ...(device ? { device } : {}), ...body };
  const r = await fetchRetry(GUILD_FN, { method: "POST", headers: { "Content-Type": "application/json", apikey: SUPABASE_KEY }, body: JSON.stringify(body) });
  let j = {};
  try { j = await r.json(); } catch { /* */ }
  if (!r.ok) throw new Error(j.error || `erreur ${r.status}`);
  return j;
}
function gSave() {
  try {
    if (GH.slug) localStorage.setItem("wf_guild", JSON.stringify({ slug: GH.slug, code: GH.code }));
    else localStorage.removeItem("wf_guild");
    if (GH.me) localStorage.setItem("wf_guild_me", GH.me);
  } catch { /* */ }
}
function gApply(raw) {
  GH.raw = raw;
  GH.data = null; GCTX.clear();
  if (raw) { try { GH.data = gParse(raw); } catch (e) { GH.err = e.message; } }
}
async function gLoad(silent) {
  if (!GH.slug) return;
  GH.loading = !silent; GH.lastLoad = Date.now(); if (!silent) gRender();
  try {
    // Ton identifiant de compte (lien personnel) : le serveur dit seulement quels personnages sont à toi (« mine »)
    let account = null;
    try { account = localStorage.getItem("wf_account"); } catch { /* */ }
    const j = await gCall({ action: "get", slug: GH.slug, code: GH.code, ...(account ? { account } : {}) });
    GH.role = j.role; GH.guild = j.guild; GH.history = j.history || []; GH.posts = j.posts || []; GH.chars = j.chars || []; GH.err = "";
    GH.bank = j.bank || []; GH.bankLog = j.bankLog || []; GH.ah = j.ah || []; GH.rares = j.rares || [];
    if (typeof moreRefresh === "function") moreRefresh();
    gApply(j.raw);
    gAutoChar();
    try { localStorage.setItem("wf_guild_cache", JSON.stringify(j)); } catch { /* */ }
  } catch (e) {
    GH.err = e.message;
    // Hors ligne : dernière copie de la guilde
    try { const c = JSON.parse(localStorage.getItem("wf_guild_cache") || "null"); if (c && c.guild?.slug === GH.slug && !GH.data) { GH.role = c.role; GH.guild = c.guild; GH.history = c.history || []; GH.posts = c.posts || []; gApply(c.raw); GH.err += " (copie hors ligne affichée)"; } } catch { /* */ }
    if (/code incorrect/.test(e.message)) { GH.slug = null; GH.code = null; gSave(); }
  }
  GH.loading = false;
  gRender();
}
async function gAct(body, okMsg) {
  try {
    const j = await gCall({ slug: GH.slug, code: GH.code, author: GH.me, ...body });
    if (j.posts) GH.posts = j.posts;
    if (okMsg) gToast(okMsg);
    gRender();
    return j;
  } catch (e) { gToast(e.message, true); return null; }
}
function gToast(msg, bad) {
  const t = document.createElement("div");
  t.className = "g-toast" + (bad ? " bad" : "");
  t.textContent = msg;
  document.body.appendChild(t);
  setTimeout(() => t.remove(), 3200);
}

// ---------- Synchronisation automatique ----------
// Fichier .cmd pour Windows : installe le synchroniseur (tâche planifiée toutes les 5 min, sans fenêtre) avec l'identifiant
// et le code de cette guilde. Le synchroniseur relit la sauvegarde de l'addon après chaque déconnexion ou /reload.
async function gDownloadSync(uninstall) {
  try {
    let cmd;
    const head = '@echo off\r\nset "D=%LOCALAPPDATA%\\WowForeverSync"\r\nif not exist "%D%" mkdir "%D%"\r\n' +
      'powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText(\'%~f0\'); $i=$c.LastIndexOf(\'#WFO\'+\'PS1#\'); [IO.File]::WriteAllText($env:LOCALAPPDATA+\'\\WowForeverSync\\sync.ps1\', $c.Substring($i+8), [Text.Encoding]::UTF8)"\r\n';
    if (uninstall) {
      cmd = '@echo off\r\nschtasks /Delete /TN WowForeverSync /F\r\nrmdir /S /Q "%LOCALAPPDATA%\\WowForeverSync"\r\necho Synchronisation Forever Optimizer desinstallee.\r\npause\r\n';
    } else {
      const r = await fetchRetry("sync/WowForeverSync.ps1", {}, 2, 20000);
      if (!r.ok) throw new Error("fichier introuvable");
      const q = (v) => String(v).replace(/'/g, "''");
      // Sans guilde ouverte ici : le synchroniseur se connecte tout seul à la guilde lue dans l'addon
      const ps = GH.slug && GH.code ? (await r.text()).replace("'__SLUG__'", `'${q(GH.slug)}'`).replace("'__CODE__'", `'${q(GH.code)}'`) : await r.text();
      cmd = head + 'powershell -NoProfile -ExecutionPolicy Bypass -File "%D%\\sync.ps1" -Install\r\nexit /b\r\n#WFOPS1#\r\n' + ps.replace(/\r?\n/g, "\r\n");
    }
    const a = document.createElement("a");
    a.href = URL.createObjectURL(new Blob([cmd], { type: "application/octet-stream" }));
    a.download = uninstall ? "ForeverOptimizer-desinstaller-synchro.cmd" : "ForeverOptimizer-synchro.cmd";
    document.body.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 5000);
  } catch (e) { gToast(e.message, true); }
}

// Onglet Perso rempli tout seul avec les personnages synchronisés ; « Je suis » choisi d'après le personnage importé
function gAutoChar() {
  if (!GH.chars.length) { gRenderCharPicker(); return; }
  // Compte connu (lien personnel) : ton personnage principal choisi tout seul (le plus haut niveau, puis le plus récent)
  let account = null;
  try { account = localStorage.getItem("wf_account"); } catch { /* */ }
  if (account && (!GH.me || !GH.chars.some((c) => c.name === GH.me && c.mine))) {
    const own = GH.chars.filter((c) => c.mine)
      .sort((a, b) => (Number(b.export.split("|")[3]) || 0) - (Number(a.export.split("|")[3]) || 0) || String(b.updated_at).localeCompare(String(a.updated_at)));
    const main = own.find((c) => GH.data?.members[c.name]) || own[0];
    if (main) { GH.me = main.name; gSave(); const e = $("#exportCode"); if (e && e.value.trim() !== main.export) { e.value = main.export; try { localStorage.setItem("wf_export", main.export); } catch { /* */ } analyze.silent = true; analyze(); analyze.silent = false; } }
  }
  const short = (n) => gshort(n).toLowerCase();
  const cur = $("#exportCode")?.value.trim() || "";
  const curName = cur.split("|")[4] || "";
  const pick = (curName && GH.chars.find((c) => short(c.name) === curName.toLowerCase()))
    || (GH.me && GH.chars.find((c) => c.name === GH.me));
  if (!GH.me && pick && GH.data?.members[pick.name]) { GH.me = pick.name; gSave(); }
  if (pick && pick.export !== cur && $("#exportCode")) {
    $("#exportCode").value = pick.export;
    try { localStorage.setItem("wf_export", pick.export); } catch { /* */ }
    analyze.silent = true; analyze(); analyze.silent = false;
  }
  gRenderCharPicker();
}
function gMyChars() {
  const mine = GH.me && GH.chars.find((c) => c.name === GH.me);
  const list = mine?.mine ? GH.chars.filter((c) => c.mine) : mine ? [mine] : [];
  return list.sort((a, b) => (Number(b.export.split("|")[3]) || 0) - (Number(a.export.split("|")[3]) || 0));
}
function gRenderCharPicker() {
  const box = $("#charAuto");
  if (!box) return;
  const list = gMyChars();
  if (!list.length) { box.innerHTML = GH.slug ? "" : `<p class="meta">Astuce : rejoins l'espace de ta guilde (onglet Guilde) et installe la synchronisation : ton personnage arrivera ici tout seul.</p>`; return; }
  const cur = ($("#exportCode")?.value || "").split("|")[4];
  box.innerHTML = `<div class="g-alts">${list.map((c) => { const f = c.export.split("|"); return `<button type="button" class="g-chip${f[4] === cur ? " on" : ""}" data-char="${esc(c.name)}" style="color:${gcls(f[1])[1]}">${esc(f[4])} ${esc(f[3])}</button>`; }).join("")}</div>
    <p class="meta">Synchronisé automatiquement ${esc(ago(list.find((c) => c.export.split("|")[4] === cur)?.updated_at || list[0].updated_at))}.</p>`;
  box.onclick = (ev) => {
    const b = ev.target.closest("[data-char]");
    const c = b && GH.chars.find((x) => x.name === b.dataset.char);
    if (!c) return;
    $("#exportCode").value = c.export;
    try { localStorage.setItem("wf_export", c.export); } catch { /* */ }
    analyze();
    gRenderCharPicker();
  };
}

// ---------- Rendu ----------
const GVIEWS = [["home", "🏠", "Accueil"], ["members", "👥", "Membres"], ["events", "📅", "Sorties"], ["loot", "💎", "Loot"],
  ["crafts", "🔨", "Artisanat"], ["bank", "🏦", "Banque"], ["avail", "🕒", "Dispos"], ["att", "🔑", "Accès"], ["settings", "⚙", "Réglages"]];

function gRender() {
  const out = $("#guildApp");
  if (!out) return;
  if (!ITEMS.length) { out.innerHTML = `<p class="meta">Chargement des objets…</p>`; return; }
  if (!GH.slug && !GH.local) { out.innerHTML = gConnectHtml(); gBindConnect(); return; }
  if (GH.loading && !GH.data) { out.innerHTML = `<p class="meta"><span class="spinner"></span> Chargement de la guilde…</p>`; return; }
  const g = GH.data;
  const name = GH.guild?.name || g?.name || "Guilde";
  const head = `<div class="g-head"><div><h2>🛡 ${esc(name)}</h2><div class="meta">${esc(GH.guild?.realm || g?.realm || "")}${GH.local ? " · affichage local (non partagé)" : ` · ${GH.role === "officer" ? "officier" : "membre"} · mis à jour ${esc(ago(GH.guild?.published_at))}${GH.guild?.synced_at ? " (auto)" : ""}`}</div></div>
    ${GH.local ? "" : `<button class="btn ghost sm" data-g="refresh" type="button" aria-label="Actualiser">⟳</button>`}</div>
    ${GH.err ? `<p class="warn">${esc(GH.err)}</p>` : ""}
    <nav class="g-chips">${GVIEWS.map(([k, ic, lb]) => `<button type="button" class="g-chip${GH.view === k ? " on" : ""}" data-view="${k}">${ic} ${lb}</button>`).join("")}</nav>`;
  let body = "";
  if (!g && GH.view !== "settings" && GH.view !== "home" && GH.view !== "bank") body = gNoDataHtml();
  else body = ({ home: gHomeHtml, members: gMembersHtml, events: gEventsHtml, loot: gLootHtml, crafts: gCraftsHtml, bank: gBankHtml, avail: gAvailHtml, att: gAttHtml, settings: gSettingsHtml }[GH.view] || gHomeHtml)();
  out.innerHTML = head + body;
  gBind();
  gDrawQr();
}
// Code QR du lien personnel (bibliothèque qrcodejs, chargée seulement quand il est affiché)
function gDrawQr() {
  const box = $("#gQr");
  if (!box) return;
  const draw = () => { box.innerHTML = ""; new QRCode(box, { text: box.dataset.link, width: 200, height: 200, correctLevel: QRCode.CorrectLevel.M }); };
  if (window.QRCode) return draw();
  if (gDrawQr.loading) return;
  gDrawQr.loading = true;
  const sc = document.createElement("script");
  sc.src = "https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js";
  sc.onload = () => { gDrawQr.loading = false; if ($("#gQr")) gDrawQr(); };
  sc.onerror = () => { gDrawQr.loading = false; box.innerHTML = `<p class="meta">Code QR indisponible : copie le lien ci-dessous.</p>`; };
  document.head.appendChild(sc);
}
function gNoDataHtml() {
  return `<div class="card"><p>Pas encore de données de la guilde.</p>${GH.local ? "" : `<p>Installe la <a href="#" data-view="settings">synchronisation automatique</a> sur ton PC (une seule fois) : après ta prochaine déconnexion du jeu, tout arrive ici tout seul.</p>`}</div>`;
}

function gConnectHtml() {
  return `<div class="card g-connect">
    <h2>🛡 Ta guilde, toute seule</h2>
    <p>Rien à saisir : la synchronisation lit ta guilde dans l'addon et la connecte au site.</p>
    <ol><li>Sur ton PC, télécharge et ouvre ce fichier (une seule fois) :<div class="btns"><button class="btn" type="button" data-g="sync">⬇ Installer la synchronisation</button></div></li>
      <li>Joue, puis déconnecte-toi ou fais <code>/reload</code> : ta guilde, tes personnages, l'HV et tes sacs partent tout seuls.</li>
      <li>Le site s'ouvre alors sur ton PC, déjà connecté. Pour ton téléphone : scanne le code QR affiché dans Guilde → Réglages.</li></ol>
    <p class="meta">Un espace partagé pour toute la guilde : membres et rerolls, sorties, conseil de loot, artisanat, disponibilités, accès, banque. Le premier membre qui installe la synchronisation crée l'espace ; les suivants le rejoignent tout seuls s'ils sont dans la liste de la guilde.</p>
    <details><summary><b>Rejoindre avec un identifiant et un code</b></summary>
      <label>Identifiant de la guilde<input id="gSlug" autocomplete="off" placeholder="ex. k7m2xq9p"></label>
      <label>Code d'accès<input id="gCode" type="password" autocomplete="off" placeholder="code membre ou officier"></label>
      <button class="btn" data-g="join" type="button">Entrer</button>
      <p class="meta">Ton officier te donne l'identifiant et le code, ou un lien d'invitation qui les remplit pour toi.</p>
    </details>
    <details><summary><b>Créer l'espace à la main</b> (sans la synchronisation)</summary>
      <label>Nom de la guilde<input id="gName" autocomplete="off"></label>
      <label>Royaume<input id="gRealm" autocomplete="off"></label>
      <label>Code membre (à donner aux joueurs, 6 caractères min.)<input id="gMc" autocomplete="off"></label>
      <label>Code officier (à garder pour les officiers)<input id="gOc" type="password" autocomplete="off"></label>
      <button class="btn" data-g="create" type="button">Créer</button>
    </details>
    <details><summary>Afficher un export sans le partager</summary>
      <textarea id="gLocal" rows="3" placeholder="WFOG2|…"></textarea>
      <button class="btn ghost" data-g="local" type="button">Afficher sur cet appareil</button>
    </details>
    <p id="gErr" class="down"></p>
  </div>`;
}
function gBindConnect() {
  const err = (m) => { $("#gErr").textContent = m; };
  document.querySelector('[data-g="join"]').onclick = async () => {
    const slug = $("#gSlug").value.trim().toLowerCase(), code = $("#gCode").value.trim();
    if (!slug || !code) return err("Indique l'identifiant et le code.");
    GH.slug = slug; GH.code = code; gSave(); await gLoad();
    if (!GH.slug) err("Identifiant ou code incorrect.");
  };
  document.querySelector('[data-g="create"]').onclick = async () => {
    try {
      const j = await gCall({ action: "create", name: $("#gName").value, realm: $("#gRealm").value, memberCode: $("#gMc").value, officerCode: $("#gOc").value });
      GH.slug = j.slug; GH.code = $("#gOc").value.trim(); GH.view = "settings"; gSave(); await gLoad();
      gToast("Espace créé : publie maintenant l'export de la guilde.");
    } catch (e) { err(e.message); }
  };
  document.querySelector('[data-g="local"]').onclick = () => {
    try { const raw = $("#gLocal").value; gParse(raw); GH.local = true; gApply(raw); try { localStorage.setItem("wfo-guild", raw); } catch { /* */ } gRender(); }
    catch (e) { err(e.message); }
  };
}

// Qui suis-je (pour signer les messages) : un des personnages de la guilde
function gMeHtml() {
  const names = GH.data ? Object.keys(GH.data.members).sort() : [];
  return `<label class="g-me">Je suis <select data-g="me"><option value="">— choisis ton personnage —</option>${names.map((n) => `<option${n === GH.me ? " selected" : ""} value="${esc(n)}">${esc(gshort(n))}</option>`).join("")}</select></label>`;
}

function gHomeHtml() {
  const g = GH.data;
  let kpi = "";
  if (g) {
    const P = gPlayers(g);
    const roles = { T: 0, H: 0, D: 0 }; P.forEach((p) => { roles[p.main.role] = (roles[p.main.role] || 0) + 1; });
    const l60 = P.filter((p) => p.main.level >= 60);
    const avg = l60.length ? l60.reduce((s, p) => s + p.main.ilvl, 0) / l60.length : 0;
    // Progression depuis la plus ancienne copie de l'historique
    const first = (GH.history.length > 1 ? GH.history[0]?.summary : null) || {};
    const prevAvg = (() => { const xs = l60.map((p) => first[p.main.name]?.[1]).filter((x) => x); return xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null; })();
    const new60 = GH.history.length > 1 ? Object.values(g.members).filter((m) => m.level >= 60 && first[m.name] && first[m.name][0] < 60) : [];
    kpi = `<div class="g-kpis">
      <div class="g-kpi"><b>${P.length}</b><span>joueurs</span></div>
      <div class="g-kpi"><b>${Object.keys(g.members).length}</b><span>personnages</span></div>
      <div class="g-kpi"><b>${l60.length}</b><span>niveau 60</span></div>
      <div class="g-kpi"><b>${fmt(avg, 1)}</b><span>iLvl moyen des 60${prevAvg ? ` <small class="${avg >= prevAvg ? "up" : "down"}">${avg >= prevAvg ? "+" : ""}${fmt(avg - prevAvg, 1)}</small>` : ""}</span></div>
      <div class="g-kpi"><b>${roles.T}/${roles.H}/${roles.D}</b><span>tanks / soigneurs / DPS</span></div>
      <div class="g-kpi"><b>${l60.filter((p) => p.main.pct >= 90).length}</b><span>60 équipés à 90 % +</span></div>
    </div>
    ${new60.length ? `<p class="up">🎉 Nouveaux niveau 60 : ${new60.map((m) => esc(gshort(m.name))).join(", ")}</p>` : ""}`;
  }
  const next = g ? g.events.filter((e) => e.date * 1000 > Date.now() - 3 * 3600e3).sort((a, b) => a.date - b.date)[0] : null;
  const news = GH.posts.filter((p) => p.kind === "news" && !p.parent_id).slice(0, 5);
  const lfg = GH.posts.filter((p) => p.kind === "lfg" && !p.parent_id && p.status !== "closed" && Date.now() - new Date(p.created_at).getTime() < 3 * 86400e3);
  const openCrafts = GH.posts.filter((p) => p.kind === "craft" && !p.parent_id && p.status !== "done" && p.status !== "closed");
  return `${kpi}
    ${!g ? gNoDataHtml() : ""}
    ${next ? `<div class="card"><h3>📅 Prochaine sortie</h3>${gEventCard(next, true)}</div>` : ""}
    ${GH.local ? "" : `<div class="card"><h3>📣 Annonces</h3>
      ${news.map((p) => gPostHtml(p)).join("") || `<p class="meta">Aucune annonce.</p>`}
      ${GH.role === "officer" ? gComposer("news", "Nouvelle annonce", "Texte de l'annonce…") : ""}
    </div>
    <div class="card"><h3>🙋 Cherche groupe</h3>
      <p class="meta">Donjon, quête de groupe, accès, farm : propose une sortie, les autres s'ajoutent.</p>
      ${lfg.map((p) => gPostHtml(p)).join("") || `<p class="meta">Personne ne cherche de groupe pour l'instant.</p>`}
      ${gComposer("lfg", "Ex. : Strat vivante ce soir 21h", "Détails (rôles cherchés, objectif…)")}
    </div>
    ${openCrafts.length ? `<div class="card"><h3>🔨 Commandes d'artisanat en cours</h3>${openCrafts.slice(0, 5).map((p) => gPostHtml(p)).join("")}<p><a href="#" data-view="crafts">Toutes les commandes ›</a></p></div>` : ""}`}`;
}

function gComposer(kind, ph, ph2) {
  if (!GH.me) return `<div class="g-compose">${gMeHtml()}<p class="meta">Choisis ton personnage pour écrire.</p></div>`;
  return `<div class="g-compose" data-kind="${kind}">
    <input class="g-title" maxlength="120" placeholder="${esc(ph)}">
    <textarea class="g-body" rows="2" maxlength="2000" placeholder="${esc(ph2)}"></textarea>
    <div class="g-row2"><span class="meta">en tant que <b>${esc(gshort(GH.me))}</b></span><button class="btn sm" type="button" data-g="post">Publier</button></div>
  </div>`;
}
function gPostHtml(p) {
  const replies = GH.posts.filter((r) => r.parent_id === p.id).sort((a, b) => new Date(a.created_at) - new Date(b.created_at));
  // « mine » vient du serveur (ton compte ou ce navigateur) : seul l'auteur réel ou un officier peut supprimer
  const mine = GH.me && p.author === GH.me, off = GH.role === "officer";
  const own = p.mine === true || (p.mine === undefined && mine);
  const joined = p.data?.join || [];
  const st = { open: "", taken: `<span class="badge tag">pris en charge${p.data?.taker ? " par " + esc(gshort(p.data.taker)) : ""}</span>`, done: `<span class="badge tag up">terminé</span>`, closed: `<span class="badge off">fermé</span>` }[p.status] || "";
  let actions = "";
  if (p.kind === "lfg" && GH.me && !mine) actions += joined.includes(GH.me) ? `<button class="btn ghost sm" data-g="leave" data-id="${p.id}" type="button">Me retirer</button>` : `<button class="btn ghost sm" data-g="join-post" data-id="${p.id}" type="button">Je viens</button>`;
  if (p.kind === "craft" && GH.me) {
    if (p.status === "open") actions += `<button class="btn ghost sm" data-g="take" data-id="${p.id}" type="button">Je m'en occupe</button>`;
    if (p.status === "taken" && (mine || p.data?.taker === GH.me || off)) actions += `<button class="btn ghost sm" data-g="done" data-id="${p.id}" type="button">Terminé</button>`;
  }
  if (GH.me) actions += `<button class="btn ghost sm" data-g="reply" data-id="${p.id}" type="button">Répondre</button>`;
  if (own || off) actions += `<button class="btn ghost sm" data-g="del" data-id="${p.id}" type="button" aria-label="Supprimer">🗑</button>`;
  const crafters = p.kind === "craft" && p.data?.crafters?.length ? `<div class="meta">Artisans qui connaissent la recette : ${p.data.crafters.map((n) => esc(gshort(n))).join(", ")}</div>` : "";
  return `<div class="g-post">
    <div class="g-post-h"><b>${esc(p.title || "")}</b> ${st}</div>
    ${p.body ? `<div class="g-post-b">${esc(p.body).replace(/\n/g, "<br>")}</div>` : ""}
    ${crafters}
    ${p.kind === "lfg" ? `<div class="meta">Participants (${joined.length + 1}) : ${[p.author, ...joined].map((n) => esc(gshort(n))).join(", ")}</div>` : ""}
    <div class="meta">${esc(gshort(p.author))} · ${esc(ago(p.created_at))}</div>
    ${replies.map((r) => `<div class="g-reply"><b>${esc(gshort(r.author))}</b> ${esc(r.body || "")} <span class="meta">· ${esc(ago(r.created_at))}</span>${(r.mine === true || (r.mine === undefined && GH.me === r.author) || off) ? ` <button class="lnk" data-g="del" data-id="${r.id}" type="button">supprimer</button>` : ""}</div>`).join("")}
    ${actions ? `<div class="g-actions">${actions}</div>` : ""}
  </div>`;
}

// ---------- Membres ----------
function gMembersHtml() {
  const g = GH.data, P = gPlayers(g);
  const q = GH.q.toLowerCase();
  const fold = (s) => String(s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
  const match = (m) => fold([m.name, gcls(m.class)[0], m.spec, m.rank, GROLE[m.role], ...m.profs.map((x) => x.n)].join(" ")).includes(fold(q));
  const list = P.filter((p) => !q || match(p.main) || p.alts.some(match));
  return `<div class="card"><div class="g-filter"><input id="gq" type="search" placeholder="Joueur, classe, rôle, métier, rang…" value="${esc(GH.q)}"></div>
    <p class="meta">${list.length} joueur${list.length > 1 ? "s" : ""} · touche un joueur pour sa fiche complète</p>
    <div class="g-list">${list.map((p) => {
      const m = p.main, [cn, cc] = gcls(m.class);
      const profs = m.profs.filter((x) => !["Cuisine", "Secourisme", "Pêche"].includes(x.n)).map((x) => `${esc(x.n)} ${x.r}${x.s ? ` (${esc(x.s)})` : ""}`).join(", ");
      const att = [...m.att].filter((c) => c === "1").length;
      return `<button type="button" class="g-row" data-member="${esc(m.name)}"><div class="g-av" style="border-color:${cc}">${esc(gshort(m.name)[0] || "?")}</div><div class="g-mid">
        <div class="n" style="color:${cc}">${esc(gshort(m.name))}${m.rank ? ` <span class="g-rank">${esc(m.rank)}</span>` : ""}</div>
        <div class="s">Niv ${m.level} · ${esc(m.spec || cn)} · ${GROLE[m.role] || ""}${profs ? " · " + profs : ""}${p.alts.length ? ` · +${p.alts.length} reroll${p.alts.length > 1 ? "s" : ""} (${p.alts.map((a) => `<span style="color:${gcls(a.class)[1]}">${esc(gshort(a.name))}</span> ${a.level}`).join(", ")})` : ""}</div></div>
        <div class="r"><b class="g-ilvl">iLvl ${fmt(m.ilvl, 1)}</b><br><span class="meta">${Math.round(m.pct)} % · 🔑 ${att}</span></div></button>`;
    }).join("")}</div></div>`;
}
function gOpenMember(name) {
  const g = GH.data, m = g?.members[name];
  if (!m) return;
  const ctx = gCtx(m), [cn, cc] = gcls(m.class);
  const P = gPlayers(g), pl = P.find((p) => p.main.name === name || p.alts.some((a) => a.name === name));
  const marks = {}, extra = {};
  const missing = [];
  for (const [k, , slotId] of CFG) {
    const it = ctx.cfg[k];
    const exSlot = CFG_TO_EXPORT[k];
    const ench = m.gear[exSlot]?.ench;
    if (it && !NO_ENCHANT_SLOTS.has(exSlot) && !ench && bestEnchant(exSlot, ctx.key, it)) { missing.push(CFG_LABEL[k]); marks[k] = { ench: true }; }
    if (it) extra[k] = `<div class="kv"><span>Score (${esc(PROFILES[ctx.key]?.name || "")})</span><b>${fmt(scoreItem(it, ctx.key, slotId))}</b></div>${ench ? `<div class="ench">✦ ${esc(ENCH_BY_EFFECT.get(ench)?.name || "Enchanté")}</div>` : ""}`;
  }
  // Améliorations : meilleur plan avec ce qui est disponible en jeu à son niveau
  let plan = [];
  if (m.hasGear) {
    const best = withHit(ctx.hit, () => optimize({ key: ctx.key, cls: m.class, lvl: m.level, usable: true, minQ: 0, live: true }, { ...ctx.cfg }));
    plan = CFG.filter(([k]) => best.cfg[k] && best.cfg[k].id !== ctx.cfg[k]?.id && !(k === "oh" && best.cfg.mh?.inventory_type === "TWOHWEAPON"))
      .map(([k]) => { const t = { ...ctx.cfg, [k]: best.cfg[k] }; if (k === "mh" && best.cfg[k].inventory_type === "TWOHWEAPON") t.oh = null; return { k, it: best.cfg[k], g: withHit(ctx.hit, () => cfgScore(t, ctx.key).score) - ctx.cur }; })
      .filter((x) => x.g > 0.05).sort((a, b) => b.g - a.g);
    for (const x of plan) marks[x.k] = { ...(marks[x.k] || {}), up: true };
    for (const [k] of CFG) if (ctx.cfg[k] && !marks[k]?.up) marks[k] = { ...(marks[k] || {}), best: true };
  }
  const att = GATT.map((a, i) => ({ a, ok: m.att[i] === "1", step: m.steps[i] || 0 }));
  const race = gRace(m);
  $("#sheetBody").onclick = null;
  $("#sheetBody").innerHTML = `<div class="g-sheet">
    ${m.hasGear ? dollHtml("g", ctx.cfg, { title: `<span style="color:${cc}">${esc(gshort(m.name))}</span>`,
      subtitle: `${m.level} ${esc(race?.name_fr || m.race || "")} ${esc(cn)}<br>${esc(m.spec || "")}`,
      kpis: `<div class="dkpi"><span>iLvl</span><b>${fmt(m.ilvl, 1)}</b></div><div class="dkpi"><span>Optimal</span><b>${Math.round(m.pct)} %</b></div>`, marks, extra })
      : `<h2 style="color:${cc}">${esc(gshort(m.name))}</h2><p>${m.level} ${esc(race?.name_fr || m.race || "")} ${esc(cn)} · ${esc(m.spec || "")}</p><p class="meta">Équipement inconnu : ce joueur doit mettre l'addon à jour (3.5+).</p>`}
    <div class="g-tags">${m.rank ? `<span class="badge tag">${esc(m.rank)}</span>` : ""}<span class="badge tag">${GROLE[m.role] || ""}</span>${m.pvpRank ? `<span class="badge tag">JcJ rang ${m.pvpRank}</span>` : ""}${m.hk ? `<span class="badge tag">${m.hk.toLocaleString("fr")} victoires honorables</span>` : ""}${m.t ? `<span class="badge tag">fiche ${esc(ago(m.t * 1000))}</span>` : ""}</div>
    ${m.note ? `<p>« ${esc(m.note)} »</p>` : ""}
    ${m.hasGear ? view3dHtml(Object.values(ctx.cfg), { race: race?.id, cls: m.class }) : ""}
    ${m.hasGear ? withHit(ctx.hit, () => capsHtml(ctx.cfg, ctx.key)) : ""}
    ${missing.length ? `<p class="warn">✦ Sans enchantement : ${missing.map(esc).join(", ")}</p>` : ""}
    ${plan.length ? `<h3>⬆ Améliorations prioritaires</h3><ol class="prio">${plan.slice(0, 8).map((x) => `<li class="item-link" data-id="${x.it.id}">${iconHtml(x.it, "sm")}<span><b>${CFG_LABEL[x.k]}</b> : <span class="q-${esc(x.it.quality)}">${esc(x.it.name_fr)}</span><br><span class="meta">${esc(sourceLine(x.it, 1))}</span></span><span class="up">+${fmt(x.g, 0)}</span></li>`).join("")}</ol>` : m.hasGear ? `<p class="up">✓ Équipement déjà optimal avec ce qui est disponible.</p>` : ""}
    <h3>🔑 Accès</h3><div class="g-att">${att.map((x) => `<span class="${x.ok ? "up" : "meta"}">${x.ok ? "✓" : x.step ? `◐ étape ${x.step}` : "✗"} ${esc(x.a.name)}</span>`).join("")}</div>
    ${gTalentsHtml(m)}
    ${m.profs.length ? `<h3>🔨 Métiers</h3><p>${m.profs.map((p) => `${esc(p.n)} ${p.r}${p.s ? ` <b>${esc(p.s)}</b>` : ""}${m.recipes[p.n] ? ` <span class="meta">(${m.recipes[p.n].length} recettes)</span>` : ""}`).join(" · ")}</p>` : ""}
    ${pl && (pl.alts.length || pl.main.name !== name) ? `<h3>👥 Personnages du joueur</h3><div class="g-alts">${[pl.main, ...pl.alts].map((a) => `<button type="button" class="g-chip${a.name === name ? " on" : ""}" data-member="${esc(a.name)}" style="color:${gcls(a.class)[1]}">${esc(gshort(a.name))} ${a.level}</button>`).join("")}</div>` : ""}
  </div>`;
  $("#sheetBody").scrollTop = 0;
  $("#sheet").classList.add("single");
  $("#sheet").hidden = false;
  document.body.classList.add("noscroll");
  $("#sheetBody").onclick = (ev) => {
    const b = ev.target.closest("[data-member]");
    if (b) { gOpenMember(b.dataset.member); return; }
    const row = ev.target.closest(".item-link[data-id]");
    if (row && BY_ID.has(Number(row.dataset.id))) openItemSheet(BY_ID.get(Number(row.dataset.id)));
  };
}

// ---------- Sorties et composition ----------
const BUFFS = [
  ["PRIEST", "Robustesse (Prêtre)"], ["MAGE", "Intelligence des arcanes (Mage)"], ["DRUID", "Marque du fauve (Druide)"],
  ["WARLOCK", "Pierres de soins et malédictions (Démoniste)"], ["PALADIN", "Bénédictions (Paladin, Alliance)"], ["SHAMAN", "Totems (Chaman, Horde)"],
  ["WARRIOR", "Cri de guerre (Guerrier)"], ["ROGUE", "Interruptions (Voleur)"], ["HUNTER", "Aura de précision (Chasseur)"],
];
function gEventCard(e, compact) {
  const g = GH.data;
  const y = e.signups.filter((s) => s.st === "Y"), mb = e.signups.filter((s) => s.st === "M"), n = e.signups.filter((s) => s.st === "N");
  const r = { T: 0, H: 0, D: 0 }; y.forEach((s) => { r[s.role] = (r[s.role] || 0) + 1; });
  const d = new Date(e.date * 1000).toLocaleString("fr-BE", { weekday: "long", day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" });
  const chars = y.map((s) => g.members[s.char] || g.members[s.who]).filter(Boolean);
  const cls = new Set(chars.map((m) => m.class));
  const attKey = RAID_ATT.find(([re]) => re.test(e.raid))?.[1];
  const ai = GATT.findIndex((a) => a.key === attKey);
  const noAtt = ai >= 0 ? chars.filter((m) => m.att[ai] !== "1") : [];
  const fac = (() => { const f = chars.map((m) => gRace(m)?.faction).find(Boolean); return f; })();
  const buffs = BUFFS.filter(([c]) => !(fac === 1 && c === "SHAMAN") && !(fac === 2 && c === "PALADIN"));
  const who = (l) => l.map((s) => { const m = g.members[s.char] || g.members[s.who]; return `<span style="color:${gcls(m?.class)[1]}">${esc(gshort(s.char || s.who))}</span>`; }).join(", ") || "—";
  return `<div class="g-event">
    <div class="n">${esc(e.raid)} — ${esc(d)}</div>
    <div class="meta">par ${esc(gshort(e.by))}${e.note ? " · " + esc(e.note) : ""}</div>
    <div class="g-kpis sm"><div class="g-kpi"><b class="up">${y.length}</b><span>présents</span></div><div class="g-kpi"><b>${r.T}/${r.H}/${r.D}</b><span>T / H / DPS</span></div><div class="g-kpi"><b>${mb.length}</b><span>peut-être</span></div></div>
    ${noAtt.length ? `<p class="warn">🔑 Sans l'accès ${esc(GATT[ai].name)} : ${noAtt.map((m) => esc(gshort(m.name))).join(", ")}</p>` : ""}
    ${compact ? "" : `<div class="g-buffs">${buffs.map(([c, lb]) => `<span class="${cls.has(c) ? "up" : "down"}">${cls.has(c) ? "✓" : "✗"} ${esc(lb)}</span>`).join("")}</div>
    <div><span class="up">Présents :</span> ${who(y)}</div><div><span style="color:#ffd100">Peut-être :</span> ${who(mb)}</div><div><span class="down">Absents :</span> ${who(n)}</div>
    ${y.length >= 5 ? `<details><summary>Groupes suggérés</summary>${gGroupsHtml(chars)}</details>` : ""}`}
  </div>`;
}
// Groupes de 5 : un soigneur par groupe, tanks d'abord, mêlée avec mêlée, distance avec distance
function gGroupsHtml(chars) {
  const kind = (m) => m.role === "T" ? 0 : m.role === "H" ? 4 : ["WARRIOR", "ROGUE"].includes(m.class) || (m.class === "SHAMAN" && /amélio/i.test(m.spec)) || (m.class === "DRUID" && /farouche|féral/i.test(m.spec)) || (m.class === "PALADIN" && /vindicte/i.test(m.spec)) ? 1 : m.class === "HUNTER" ? 2 : 3;
  const n = Math.ceil(chars.length / 5), groups = Array.from({ length: n }, () => []);
  const heal = chars.filter((m) => kind(m) === 4), rest = chars.filter((m) => kind(m) !== 4).sort((a, b) => kind(a) - kind(b));
  heal.forEach((m, i) => groups[i % n].push(m));
  let gi = 0;
  for (const m of rest) { while (groups[gi].length >= 5) gi = (gi + 1) % n; groups[gi].push(m); if (groups[gi].length >= 5) gi = (gi + 1) % n; }
  return `<div class="g-groups">${groups.map((gr, i) => `<div class="g-group"><b>Groupe ${i + 1}</b>${gr.map((m) => `<div style="color:${gcls(m.class)[1]}">${esc(gshort(m.name))} <span class="meta">${GROLE[m.role]?.split(" ")[0] || ""}</span></div>`).join("")}</div>`).join("")}</div>`;
}
function gEventsHtml() {
  const g = GH.data;
  const ev = g.events.filter((e) => e.date * 1000 > Date.now() - 6 * 3600e3).sort((a, b) => a.date - b.date);
  return `<div class="card"><h3>📅 Sorties prévues</h3><p class="meta">Les sorties et inscriptions se gèrent en jeu (<code>/wfo guilde</code> → Sorties) puis arrivent ici à chaque export.</p>
    ${ev.map((e) => gEventCard(e, false)).join("") || `<p class="meta">Aucune sortie prévue.</p>`}</div>`;
}

// ---------- Loot ----------
function gInstances() {
  const z = new Map();
  for (const it of ITEMS) {
    for (const s of it.sources || []) {
      if (s.t !== "drop" || !s.zid || !(s.d === 1 || s.d === 2 || RAID_ZONES.has(s.zid))) continue;
      if (!z.has(s.zid)) z.set(s.zid, { zid: s.zid, name: nameFr("zone", s.zid, s.z), raid: s.d === 2 || RAID_ZONES.has(s.zid), items: new Map(), live: false });
      const x = z.get(s.zid);
      x.items.set(it.id, { it, boss: s.n || "Butin" });
      if (it.live) x.live = true;
    }
  }
  // Raids d'abord, ceux déjà ouverts en premier ; les instances pas encore ouvertes servent à préparer le loot
  return [...z.values()].filter((x) => x.items.size >= 5).sort((a, b) => (b.raid - a.raid) || (b.live - a.live) || a.name.localeCompare(b.name, "fr"));
}
function gLootHtml() {
  const g = GH.data;
  const inst = gInstances();
  if (!inst.length) return `<p class="meta">Aucune table de butin.</p>`;
  if (!GH.lootZone || !inst.some((x) => x.zid === GH.lootZone)) GH.lootZone = (inst.find((x) => x.raid && x.live) || inst.find((x) => x.live) || inst[0]).zid;
  const z = inst.find((x) => x.zid === GH.lootZone);
  const chars = Object.values(g.members).filter((m) => m.hasGear && m.level >= 50);
  const noGear = Object.values(g.members).filter((m) => !m.hasGear && m.level >= 50).length;
  const rows = [...z.items.values()];
  // Gains de chaque personnage pour chaque objet
  const table = rows.map(({ it, boss }) => {
    const ranked = chars.map((m) => ({ m, x: gGain(m, it, gCtx(m)) })).filter((r) => r.x && r.x.g > 0.05).sort((a, b) => b.x.pct - a.x.pct);
    return { it, boss, ranked };
  });
  const sel = `<select data-g="zone">${inst.map((x) => `<option value="${x.zid}"${x.zid === z.zid ? " selected" : ""}>${x.raid ? "🐉" : "🏰"} ${esc(x.name)} (${x.items.size})${x.live ? "" : " · à venir"}</option>`).join("")}</select>`;
  const modes = `<div class="g-seg"><button type="button" data-loot="items" class="${GH.lootMode === "items" ? "on" : ""}">Par objet</button><button type="button" data-loot="players" class="${GH.lootMode === "players" ? "on" : ""}">Par joueur</button></div>`;
  let body;
  if (GH.lootMode === "players") {
    const per = chars.map((m) => ({ m, list: table.map((t) => ({ it: t.it, boss: t.boss, x: t.ranked.find((r) => r.m === m)?.x })).filter((r) => r.x).sort((a, b) => b.x.pct - a.x.pct) }))
      .filter((p) => p.list.length).sort((a, b) => b.list[0].x.pct - a.list[0].x.pct);
    body = per.map((p) => `<details class="place"><summary><span class="pl" style="color:${gcls(p.m.class)[1]}">${esc(gshort(p.m.name))}${p.m.main ? ' <span class="meta">(reroll)</span>' : ""}</span><span class="pn">${p.list.length} objet${p.list.length > 1 ? "s" : ""} · <b class="up">+${fmt(p.list[0].x.pct, 0)} %</b></span></summary>
      ${p.list.slice(0, 6).map((r) => `<div class="pitem item-link" data-id="${r.it.id}">${iconHtml(r.it, "sm")}<span><span class="q-${esc(r.it.quality)}">${esc(r.it.name_fr)}</span><br><span class="meta">${esc(r.boss)} · remplace ${esc(r.x.cur?.name_fr || "emplacement vide")}</span></span><span class="up">+${fmt(r.x.pct, 1)} %</span></div>`).join("")}</details>`).join("") || `<p class="meta">Personne n'y gagne.</p>`;
  } else {
    const byBoss = new Map();
    for (const t of table) { if (!byBoss.has(t.boss)) byBoss.set(t.boss, []); byBoss.get(t.boss).push(t); }
    body = [...byBoss].map(([boss, list]) => `<h3>${esc(boss)}</h3>${list.sort((a, b) => (b.ranked[0]?.x.pct || 0) - (a.ranked[0]?.x.pct || 0)).map((t) => `<div class="g-loot">
      <div class="item-link g-loot-h" data-id="${t.it.id}">${iconHtml(t.it, "sm")}<span class="q-${esc(t.it.quality)}">${esc(t.it.name_fr)}</span></div>
      <div class="g-loot-r">${t.ranked.slice(0, 5).map((r, i) => `<span class="${i === 0 ? "g-first" : ""}"><b style="color:${gcls(r.m.class)[1]}">${esc(gshort(r.m.name))}</b>${r.m.main ? "<sup>R</sup>" : ""} +${fmt(r.x.pct, 1)} %</span>`).join("") || `<span class="meta">personne n'y gagne (désenchanter)</span>`}</div>
    </div>`).join("")}`).join("");
  }
  return `<div class="card"><h3>💎 Conseil de loot</h3>
    <p class="meta">Gain réel de chaque objet sur l'équipement porté de chaque personnage (spé déclarée dans l'addon, ensembles compris). <sup>R</sup> = reroll.${noGear ? ` ${noGear} personnage${noGear > 1 ? "s" : ""} sans équipement connu (addon à mettre à jour).` : ""}</p>
    <div class="g-filter">${sel}${modes}</div>${body}</div>`;
}

// ---------- Banque de guilde ----------
// Contenu (banque du jeu et personnages « banque »), historique des dépôts et retraits, bilan par membre.
// Envoyé par l'addon via le synchroniseur ; les journaux du jeu (25 lignes par onglet) sont gardés en entier.
const GB_KIND = { deposit: ["Dépôt", true], depositSummary: ["Dépôt", true], withdraw: ["Retrait", false], withdrawForTab: ["Retrait", false],
  repair: ["Réparation", false], move: ["Déplacement", null], buyTab: ["Achat d'onglet", false] };
const GB_Q = ["POOR", "COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY"];
function gbItem(id, name, q) {
  const it = BY_ID.get(id);
  const nm = it?.name_fr || name || `Objet ${id}`;
  const qual = it?.quality || GB_Q[q ?? 1] || "COMMON";
  return { html: `${iconHtml(it || { quality: qual }, "sm")}<span class="q-${esc(qual)}">${esc(nm)}</span>`, name: nm, equip: !!it };
}
function gBankHtml() {
  const fold = (s) => String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  const q = fold(GH.q);
  const seg = `<div class="g-seg">${[["log", "Historique"], ["content", "Contenu"], ["members", "Par membre"]].map(([k, l]) =>
    `<button type="button" data-bank="${k}" class="${GH.bankMode === k ? "on" : ""}">${l}</button>`).join("")}</div>`;
  const search = `<input id="gq" type="search" placeholder="${GH.bankMode === "content" ? "Nom d'objet" : "Membre ou objet"}" value="${esc(GH.q)}">`;
  const empty = `<p class="meta">Rien pour l'instant. La banque arrive toute seule : un membre ouvre la banque de guilde en jeu (ou se connecte sur le personnage « banque », celui dont la note de guilde contient « banque »), puis se déconnecte avec la synchronisation installée.</p>`;
  let body = "";
  if (GH.bankMode === "content") {
    const merged = new Map();
    for (const src of GH.bank) {
      for (const [id, n] of Object.entries(src.items || {})) {
        const k = Number(id), nm = (src.names || {})[id];
        const m = merged.get(k) || { n: 0, where: [], name: nm?.[0], q: nm?.[1] };
        m.n += n; m.where.push(src.source); merged.set(k, m);
      }
    }
    const rows = [...merged].map(([id, m]) => ({ id, m, it: gbItem(id, m.name, m.q) }))
      .filter((r) => !q || fold(r.it.name).includes(q)).sort((a, b) => a.it.name.localeCompare(b.it.name, "fr"));
    const heads = GH.bank.map((b) => `<span class="g-pill">${esc(b.source)} · ${esc(money(b.money) || "0 po")} · vu ${esc(ago(b.seen_at))}</span>`).join(" ");
    body = GH.bank.length ? `<p class="meta">${heads}</p><p class="meta">${rows.length} objet${rows.length > 1 ? "s" : ""}</p>
      <div class="g-list">${rows.map((r) => `<div class="pitem${r.it.equip ? " item-link" : ""}"${r.it.equip ? ` data-id="${r.id}"` : ""}>${r.it.html}<span class="meta">${esc(r.m.where.join(", "))}</span><b>×${r.m.n}</b></div>`).join("")}</div>` : empty;
  } else if (GH.bankMode === "members") {
    const by = new Map();
    for (const e of GH.bankLog) {
      const k = GB_KIND[e.kind] || ["?", null];
      const r = by.get(e.who) || { who: e.who, di: 0, wi: 0, dm: 0, wm: 0, last: e.t };
      if (k[1] === true) { if (e.money) r.dm += e.money; else r.di += e.qty || 1; }
      if (k[1] === false) { if (e.money) r.wm += e.money; else r.wi += e.qty || 1; }
      by.set(e.who, r);
    }
    const rows = [...by.values()].filter((r) => !q || fold(r.who).includes(q)).sort((a, b) => (b.di + b.dm / 1e4) - (a.di + a.dm / 1e4));
    body = rows.length ? `<table class="g-table"><thead><tr><th>Membre</th><th>Dépôts</th><th>Retraits</th><th>Dernière fois</th></tr></thead><tbody>
      ${rows.map((r) => `<tr><td>${esc(gshort(r.who))}</td><td class="up">${r.di} obj.${r.dm ? ` · ${esc(money(r.dm))}` : ""}</td><td class="down">${r.wi} obj.${r.wm ? ` · ${esc(money(r.wm))}` : ""}</td><td class="meta">${esc(ago(r.last))}</td></tr>`).join("")}
      </tbody></table>` : empty;
  } else {
    const rows = GH.bankLog.map((e) => ({ e, it: e.item_id ? gbItem(e.item_id, e.item_name, e.item_q) : null }))
      .filter(({ e, it }) => !q || fold(e.who).includes(q) || (it && fold(it.name).includes(q))).slice(0, 400);
    body = rows.length ? `<div class="g-list">${rows.map(({ e, it }) => {
      const k = GB_KIND[e.kind] || [e.kind, null];
      const sign = k[1] === true ? "+" : k[1] === false ? "−" : "↔";
      const what = e.money ? `<span>💰 ${esc(money(e.money))}</span>` : (it ? it.html : "?");
      return `<div class="pitem${it?.equip ? " item-link" : ""}"${it?.equip ? ` data-id="${e.item_id}"` : ""}>${what}
        <span class="meta">${esc(gshort(e.who))} · ${esc(k[0])}${e.via && e.via !== "jeu" ? ` (${esc(e.via)})` : ""}${e.tab ? ` · onglet ${e.tab}` : ""} · ${esc(new Date(e.t).toLocaleString("fr", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }))}</span>
        <b class="${k[1] === true ? "up" : k[1] === false ? "down" : ""}">${sign}${e.money ? "" : (e.qty || 1)}</b></div>`;
    }).join("")}</div>` : empty;
  }
  return `<div class="card"><h3>🏦 Banque de guilde</h3><div class="g-filter">${seg}${search}</div>${body}</div>`;
}

// ---------- Artisanat ----------
async function gRecipeNames(ids) {
  const miss = ids.filter((id) => !GH.recipeNames.has(id) && !BY_ID.has(id));
  for (let i = 0; i < miss.length; i += 150) {
    const part = miss.slice(i, i + 150);
    try {
      const r = await rest(`wf_items?select=id,name_fr,name_en,quality,icon_url,gd_icon&id=in.(${part.join(",")})`);
      for (const x of r.rows) GH.recipeNames.set(x.id, { id: x.id, name_fr: x.name_fr || x.name_en, quality: x.quality, icon: x.gd_icon, icon_url: x.icon_url });
    } catch { /* */ }
    part.forEach((id) => { if (!GH.recipeNames.has(id)) GH.recipeNames.set(id, null); });
  }
}
function gRecipeIndex() {
  const idx = new Map();
  for (const m of Object.values(GH.data.members)) for (const [prof, codes] of Object.entries(m.recipes || {})) for (const c of codes) {
    if (!idx.has(c)) idx.set(c, { code: c, prof, who: [] });
    idx.get(c).who.push(m.name);
  }
  return idx;
}
function gRecipeLabel(code) {
  const id = Number(code.slice(1));
  if (code[0] === "i") { const it = BY_ID.get(id) || GH.recipeNames.get(id); return { it, name: it?.name_fr || `Objet #${id}` }; }
  const e = ENCHANTS.find((x) => x.spell_id === id);
  return { it: null, name: e?.name || `Recette #${id}` };
}
function gCraftsHtml() {
  const g = GH.data;
  const idx = gRecipeIndex();
  const need = [...idx.keys()].filter((c) => c[0] === "i").map((c) => Number(c.slice(1))).filter((id) => !BY_ID.has(id) && !GH.recipeNames.has(id));
  if (need.length) gRecipeNames(need).then(() => { if (GH.view === "crafts") gRender(); });
  const fold = (s) => String(s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
  const q = fold(GH.q);
  const found = q.length >= 2 ? [...idx.values()].map((r) => ({ ...r, ...gRecipeLabel(r.code) })).filter((r) => fold(r.name).includes(q) || fold(r.prof).includes(q)).slice(0, 40) : [];
  const by = {};
  Object.values(g.members).forEach((m) => m.profs.forEach((p) => (by[p.n] ||= []).push({ m, r: p.r })));
  const orders = GH.posts.filter((p) => p.kind === "craft" && !p.parent_id);
  return `<div class="card"><h3>🔍 Qui sait fabriquer…</h3>
      <div class="g-filter"><input id="gq" type="search" placeholder="Nom d'objet, d'enchantement ou de métier" value="${esc(GH.q)}"></div>
      ${q.length < 2 ? `<p class="meta">${idx.size.toLocaleString("fr")} recettes connues dans la guilde (partagées par l'addon quand chacun ouvre ses métiers).</p>` : found.length ? `<div class="g-list">${found.map((r) => `<div class="g-row${r.it ? " item-link" : ""}"${r.it && BY_ID.has(r.it.id) ? ` data-id="${r.it.id}"` : ""}>${r.it ? iconHtml(r.it, "sm") : `<span class="ico sm ph"></span>`}<div class="g-mid"><div class="n${r.it ? " q-" + esc(r.it.quality) : ""}">${esc(r.name)}</div><div class="s">${esc(r.prof)} · ${r.who.map((n) => `<span style="color:${gcls(g.members[n]?.class)[1]}">${esc(gshort(n))}</span>`).join(", ")}</div></div>${GH.me && !GH.local ? `<button class="btn ghost sm" type="button" data-g="order" data-code="${esc(r.code)}">Commander</button>` : ""}</div>`).join("")}</div>` : `<p class="meta">Aucune recette trouvée.</p>`}
    </div>
    ${GH.local ? "" : `<div class="card"><h3>📦 Commandes</h3>
      ${orders.filter((p) => p.status !== "done" && p.status !== "closed").map((p) => gPostHtml(p)).join("") || `<p class="meta">Aucune commande en cours.</p>`}
      ${gComposer("craft", "Objet demandé (ex. : Enchantement +15 Agilité aux gants)", "Composants fournis, prix, délai…")}
      ${orders.some((p) => p.status === "done") ? `<details><summary>Commandes terminées</summary>${orders.filter((p) => p.status === "done").slice(0, 20).map((p) => gPostHtml(p)).join("")}</details>` : ""}
    </div>`}
    <div class="card"><h3>🔨 Métiers de la guilde</h3><div class="g-list">${Object.keys(by).sort().map((k) => {
      const l = by[k].sort((a, b) => b.r - a.r);
      return `<div class="g-row"><div class="g-mid"><div class="n">${esc(k)}</div><div class="s">${l.map((x) => `<span style="color:${gcls(x.m.class)[1]}">${esc(gshort(x.m.name))}</span> ${x.r}`).join(", ")}</div></div><div class="r">${l.length}<br><span class="meta">max ${l[0].r}</span></div></div>`;
    }).join("")}</div></div>`;
}

// ---------- Disponibilités ----------
function gAvailHtml() {
  const P = gPlayers(GH.data);
  const cells = Array.from({ length: 21 }, () => ({ n: 0, T: 0, H: 0, D: 0, who: [] }));
  P.forEach((p) => [...p.main.avail].forEach((c, i) => { if (c === "1" && cells[i]) { const x = cells[i]; x.n++; x[p.main.role]++; x.who.push(gshort(p.main.name)); } }));
  const max = Math.max(1, ...cells.map((c) => c.n));
  let html = `<div class="card"><h3>🕒 Qui est disponible quand</h3><p class="meta">Chacun coche ses créneaux en jeu (<code>/wfo guilde</code> → Ma fiche). Touche une case pour voir les noms.</p><div class="g-grid"><div></div>${GDAYS.map((d) => `<div class="h">${d}</div>`).join("")}`;
  GSLOTS.forEach((s, si) => {
    html += `<div class="meta">${s[0]}</div>`;
    for (let d = 0; d < 7; d++) {
      const c = cells[d * 3 + si], k = c.n / max;
      html += `<button type="button" class="c" data-who="${esc(`${GDAYS[d]} ${s[0]} : ${c.who.join(", ") || "personne"}`)}" style="background:rgba(61,220,132,${0.08 + 0.6 * k})"><b>${c.n || "–"}</b>${c.n ? `<small>${c.T}T ${c.H}H ${c.D}D</small>` : ""}</button>`;
    }
  });
  const best = cells.map((c, i) => ({ c, i })).sort((a, b) => b.c.n - a.c.n).slice(0, 3).filter((x) => x.c.n);
  html += `</div><p id="gWho" class="meta"></p></div><div class="card"><h3>Meilleurs créneaux</h3><div class="g-list">${best.map((b) =>
    `<div class="g-row"><div class="g-mid"><div class="n">${GDAYS[Math.floor(b.i / 3)]} · ${GSLOTS[b.i % 3][0]} (${GSLOTS[b.i % 3][1]})</div><div class="s">${esc(b.c.who.join(", "))}</div></div><div class="r">${b.c.n} joueurs<br><span class="meta">${b.c.T}T ${b.c.H}H ${b.c.D}D</span></div></div>`).join("") || `<p class="meta">Personne n'a indiqué ses disponibilités.</p>`}</div></div>`;
  return html;
}

// ---------- Accès ----------
function gAttHtml() {
  const high = Object.values(GH.data.members).filter((m) => m.level >= 55);
  return `<div class="card"><h3>🔑 Accès (personnages niveau 55+)</h3><div class="g-list">${GATT.map((a, i) => {
    const ok = high.filter((m) => m.att[i] === "1"), ko = high.filter((m) => m.att[i] !== "1");
    const pct = high.length ? ok.length / high.length : 0;
    return `<details class="place"><summary><span class="pi">${a.raid ? "🐉" : "🗝"}</span><span class="pl">${esc(a.name)}</span><span class="pn">${ok.length} / ${high.length}</span></summary>
      <div class="g-bar"><i style="width:${Math.round(pct * 100)}%"></i></div>
      <div><span class="up">Ont :</span> ${ok.map((m) => esc(gshort(m.name))).join(", ") || "—"}</div>
      <div><span class="down">Manque :</span> ${ko.map((m) => `${esc(gshort(m.name))}${m.steps[i] ? ` <span class="meta">(étape ${m.steps[i]})</span>` : ""}`).join(", ") || "—"}</div></details>`;
  }).join("")}</div></div>`;
}

// ---------- Réglages ----------
function gSettingsHtml() {
  const off = GH.role === "officer";
  const invite = GH.slug ? `${location.origin}${location.pathname}#guilde=${GH.slug}` : "";
  const sync = !GH.local && GH.slug ? `<div class="card"><h3>🔄 Synchronisation automatique</h3>
      <p>Une seule installation par PC, et plus rien à faire : à chaque déconnexion du jeu (ou <code>/reload</code>), ta guilde et tes personnages arrivent ici tout seuls. Il suffit qu'un seul membre l'ait pour que toute la guilde soit à jour ; plus il y en a, plus c'est frais.</p>
      <ol class="meta"><li>Sur ton PC Windows, télécharge le fichier ci-dessous.</li><li>Double-clique dessus (si Windows avertit : « Informations complémentaires » → « Exécuter quand même »).</li><li>Un message confirme l'installation. C'est fini.</li></ol>
      <div class="btns"><button class="btn" type="button" data-g="sync">⬇ Installer la synchronisation</button><button class="btn ghost sm" type="button" data-g="unsync">Désinstaller</button></div>
      <p class="meta">Dernière synchronisation : ${esc(ago(GH.guild?.synced_at))}. Elle tourne toutes les 5 minutes, sans fenêtre, sur ton compte Windows (pas besoin d'être administrateur). Le fichier contient le code de la guilde : ne le partage qu'avec des membres.</p></div>` : "";
  let account = null;
  try { account = localStorage.getItem("wf_account"); } catch { /* */ }
  const plink = GH.slug && GH.code && account ? `${location.origin}${location.pathname}#wfo=${GH.slug}.${GH.code}.${account}` : "";
  const phone = plink ? `<div class="card"><h3>📱 Sur ton téléphone</h3><p>Scanne ce code avec l'appareil photo : le site s'ouvre connecté à ta guilde et à tes personnages.</p>
      <div id="gQr" class="g-qr" data-link="${esc(plink)}"></div>
      <div class="g-copy"><input readonly value="${esc(plink)}"><button class="btn ghost sm" type="button" data-g="copy" data-text="${esc(plink)}">Copier</button></div>
      <p class="meta">Lien personnel : il donne accès à ta guilde, ne le partage pas.</p></div>` : "";
  return `${phone}${sync}<div class="card"><h3>👤 Mon personnage</h3>${GH.data ? gMeHtml() : `<p class="meta">Disponible une fois l'export publié.</p>`}<p class="meta">Sert à signer tes messages et commandes sur cet appareil.</p></div>
    ${off || GH.local ? `<details class="card"><summary><b>📤 Publier un export à la main</b> (sans la synchronisation)</summary>
      <p class="meta">En jeu : <code>/wfo guilde</code> → <b>Export</b>, Ctrl+C, puis colle ici. À refaire après chaque soirée : l'historique garde une copie par jour.</p>
      <textarea id="gRaw" rows="4" placeholder="WFOG2|…"></textarea>
      <div class="btns"><button class="btn ghost" type="button" data-g="paste">📋 Coller</button><button class="btn" type="button" data-g="publish">${GH.local ? "Afficher" : "Publier pour la guilde"}</button></div></details>` : ""}
    ${!GH.local && GH.slug ? `<div class="card"><h3>🔗 Inviter</h3>
      <p>Identifiant de la guilde : <code>${esc(GH.slug)}</code></p>
      <p class="meta">Envoie ce lien et le <b>code membre</b> à tes joueurs (Discord, chuchotement) :</p>
      <div class="g-copy"><input readonly value="${esc(invite)}"><button class="btn ghost sm" type="button" data-g="copy" data-text="${esc(invite)}">Copier</button></div></div>` : ""}
    ${off && !GH.local ? gSyncersHtml() : ""}
    ${off ? `<div class="card"><h3>🔒 Codes d'accès</h3><p class="meta">Codes à taper sur le site (sans la synchronisation). Change-les si un joueur quitte la guilde : tous les accès sont alors coupés, sauf le tien. Les synchroniseurs des membres se reconnectent seuls avec le code de guilde de l'addon ; un ancien membre ne le peut plus.</p>
      <label>Nouveau code membre<input id="gNewMc" autocomplete="off"></label><label>Nouveau code officier<input id="gNewOc" type="password" autocomplete="off"></label>
      <button class="btn ghost" type="button" data-g="codes">Enregistrer</button></div>` : ""}
    <div class="card"><button class="btn ghost" type="button" data-g="logout">${GH.local ? "Fermer l'affichage local" : "Quitter cet espace sur cet appareil"}</button></div>`;
}

// Synchroniseurs connectés à l'espace (officiers) : qui, depuis quand, dernière utilisation ; « Couper » retire l'accès
function gSyncersHtml() {
  const list = GH.syncers;
  const rows = list ? list.map((t) => `<tr><td>${esc((t.chars || t.char || "?").split(",").map(gshort).join(", "))}${t.me ? ` <span class="badge tag">toi</span>` : ""}</td>
      <td>${t.role === "officer" ? "officier" : "membre"}</td><td class="meta">${esc(ago(t.last_used_at || t.created_at))}</td>
      <td>${t.me ? "" : `<button class="btn ghost sm" type="button" data-g="revoke" data-id="${t.id}">Couper</button>`}</td></tr>`).join("") : "";
  return `<div class="card"><h3>🔑 Synchroniseurs connectés</h3>
    <p class="meta">Chaque membre qui a installé la synchronisation a son propre accès. Celui d'un membre qui quitte la guilde est coupé tout seul (nouveau code de guilde tiré en jeu par un officier) ; tu peux aussi en couper un ici.</p>
    ${list ? (list.length ? `<table class="g-table"><thead><tr><th>Personnages</th><th>Rôle</th><th>Utilisé</th><th></th></tr></thead><tbody>${rows}</tbody></table>` : `<p class="meta">Aucun synchroniseur connecté.</p>`)
        + `<button class="btn ghost sm" type="button" data-g="syncers">Actualiser la liste</button>`
      : `<button class="btn ghost" type="button" data-g="syncers">Afficher la liste</button>`}</div>`;
}

// ---------- Événements ----------
function gBind() {
  const out = $("#guildApp");
  out.onclick = async (ev) => {
    const v = ev.target.closest("[data-view]");
    if (v) { ev.preventDefault(); GH.view = v.dataset.view; GH.q = ""; try { localStorage.setItem("wf_guild_view", GH.view); } catch { /* */ } gRender(); out.scrollIntoView({ block: "start" }); return; }
    const mb = ev.target.closest("[data-member]");
    if (mb) { gOpenMember(mb.dataset.member); return; }
    const lm = ev.target.closest("[data-loot]");
    if (lm) { GH.lootMode = lm.dataset.loot; gRender(); return; }
    const bm = ev.target.closest("[data-bank]");
    if (bm) { GH.bankMode = bm.dataset.bank; GH.q = ""; gRender(); return; }
    const who = ev.target.closest("[data-who]");
    if (who) { $("#gWho").textContent = who.dataset.who; return; }
    const b = ev.target.closest("[data-g]");
    if (!b || b.tagName === "SELECT") return;
    const id = Number(b.dataset.id), post = GH.posts.find((p) => p.id === id);
    switch (b.dataset.g) {
      case "refresh": gLoad(); break;
      case "sync": gDownloadSync(false); break;
      case "unsync": gDownloadSync(true); break;
      case "post": {
        const box = b.closest(".g-compose"), kind = box.dataset.kind;
        const title = box.querySelector(".g-title").value.trim(), body = box.querySelector(".g-body").value.trim();
        if (!title) { gToast("Ajoute un titre.", true); return; }
        const data = {};
        if (kind === "craft") {
          const fold = (s) => String(s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
          const ft = fold(title);
          const crafters = new Set();
          for (const r of gRecipeIndex().values()) { const n = fold(gRecipeLabel(r.code).name); if (n.length > 3 && (ft.includes(n) || n.includes(ft))) r.who.forEach((w) => crafters.add(w)); }
          data.crafters = [...crafters].slice(0, 12);
        }
        b.disabled = true;
        await gAct({ action: "post", kind, title, body, data }, "Publié");
        break;
      }
      case "order": {
        const r = gRecipeIndex().get(b.dataset.code), lab = gRecipeLabel(b.dataset.code);
        await gAct({ action: "post", kind: "craft", title: lab.name, body: "", data: { code: b.dataset.code, crafters: r?.who || [] } }, "Commande publiée");
        GH.q = ""; gRender();
        break;
      }
      case "join-post": await gAct({ action: "update", id, data: { join: [...new Set([...(post?.data?.join || []), GH.me])] } }); break;
      case "leave": await gAct({ action: "update", id, data: { join: (post?.data?.join || []).filter((x) => x !== GH.me) } }); break;
      case "take": await gAct({ action: "update", id, status: "taken", data: { taker: GH.me } }, "Commande prise en charge"); break;
      case "done": await gAct({ action: "update", id, status: "done" }, "Commande terminée"); break;
      case "del": if (confirm("Supprimer ce message ?")) await gAct({ action: "delete", id }); break;
      case "reply": {
        const txt = prompt("Ta réponse :");
        if (txt && txt.trim()) await gAct({ action: "post", kind: "comment", parent_id: id, title: null, body: txt.trim() });
        break;
      }
      case "paste": try { $("#gRaw").value = (await navigator.clipboard.readText()).trim(); } catch { $("#gRaw").focus(); } break;
      case "publish": {
        const raw = $("#gRaw").value.trim();
        let g;
        try { g = gParse(raw); } catch (e) { gToast(e.message, true); return; }
        if (GH.local) { gApply(raw); try { localStorage.setItem("wfo-guild", raw); } catch { /* */ } GH.view = "home"; gRender(); return; }
        b.disabled = true;
        const j = await gAct({ action: "publish", raw, summary: gSummary(g) });
        if (j) { await gLoad(true); GH.view = "home"; gToast(`Export publié : ${Object.keys(g.members).length} personnages`); gRender(); }
        b.disabled = false;
        break;
      }
      case "copy": try { await navigator.clipboard.writeText(b.dataset.text); gToast("Lien copié"); } catch { /* */ } break;
      case "codes": {
        const oc = $("#gNewOc").value.trim();
        const j = await gAct({ action: "codes", memberCode: $("#gNewMc").value, officerCode: $("#gNewOc").value });
        if (j) {
          if (oc) { GH.code = oc; gSave(); }
          gToast(j.revoked ? `Codes enregistrés : ${j.revoked} accès coupé${j.revoked > 1 ? "s" : ""}` : "Codes enregistrés");
          GH.syncers = null; gRender();
        }
        break;
      }
      case "syncers": {
        const j = await gAct({ action: "tokens" });
        if (j) { GH.syncers = j.tokens || []; gRender(); }
        break;
      }
      case "revoke": {
        if (!confirm("Couper l'accès de ce synchroniseur ? (il pourra se reconnecter seul s'il est toujours dans la guilde)")) return;
        const j = await gAct({ action: "revoke", id }, "Accès coupé");
        if (j) { GH.syncers = j.tokens || []; gRender(); }
        break;
      }
      case "logout":
        if (!confirm(GH.local ? "Fermer l'affichage ?" : "Quitter cet espace sur cet appareil ? (tu pourras revenir avec l'identifiant et le code)")) return;
        GH.slug = GH.code = GH.role = GH.guild = null; GH.local = false; gApply(null); GH.posts = []; GH.history = [];
        try { localStorage.removeItem("wf_guild_cache"); localStorage.removeItem("wfo-guild"); } catch { /* */ }
        gSave(); gRender(); break;
    }
  };
  out.onchange = (ev) => {
    const s = ev.target.closest("select[data-g]");
    if (!s) return;
    if (s.dataset.g === "me") { GH.me = s.value || null; gSave(); gRender(); gRenderCharPicker(); }
    if (s.dataset.g === "zone") { GH.lootZone = Number(s.value); gRender(); }
  };
  const qi = $("#gq");
  if (qi) {
    let t;
    qi.oninput = () => { clearTimeout(t); t = setTimeout(() => { GH.q = qi.value; const pos = qi.selectionStart; gRender(); const n = $("#gq"); if (n) { n.focus(); n.setSelectionRange(pos, pos); } }, 250); };
  }
}

// ---------- Démarrage ----------
function guildInit() {
  try {
    const s = JSON.parse(localStorage.getItem("wf_guild") || "null");
    if (s?.slug) { GH.slug = s.slug; GH.code = s.code; }
    GH.me = localStorage.getItem("wf_guild_me") || null;
    GH.view = localStorage.getItem("wf_guild_view") || "home";
    if (!GH.slug) { const raw = localStorage.getItem("wfo-guild"); if (raw) { try { gParse(raw); GH.local = true; gApply(raw); } catch { /* */ } } }
  } catch { /* */ }
  // Lien personnel (ouvert par le synchroniseur) : #wfo=identifiant.code.compte — connexion sans rien saisir
  const pl = location.hash.match(/wfo=([a-z0-9]{6,12})\.([A-Za-z0-9.]{6,40})\.([a-f0-9]{8,40})/);
  if (pl) {
    GH.slug = pl[1].toLowerCase(); GH.code = pl[2]; GH.local = false;
    try { localStorage.setItem("wf_account", pl[3]); } catch { /* */ }
    GH.me = null; gSave();
    history.replaceState(null, "", location.pathname + location.search);
    document.querySelector('.tab[data-tab="guild"]')?.click();
  }
  // Lien d'invitation : #guilde=identifiant
  const m = location.hash.match(/guilde=([a-z0-9]{6,12})/i);
  if (/^#guilde$/.test(location.hash)) document.querySelector('.tab[data-tab="guild"]')?.click();
  if (m) {
    if (GH.slug !== m[1].toLowerCase()) { GH.slug = null; GH.code = null; GH.local = false; setTimeout(() => { const i = $("#gSlug"); if (i) { i.value = m[1].toLowerCase(); $("#gCode")?.focus(); } }, 0); }
    document.querySelector('.tab[data-tab="guild"]')?.click();
  }
  // Copie hors ligne d'abord, puis le serveur
  if (GH.slug) {
    try { const c = JSON.parse(localStorage.getItem("wf_guild_cache") || "null"); if (c && c.guild?.slug === GH.slug) { GH.role = c.role; GH.guild = c.guild; GH.history = c.history || []; GH.posts = c.posts || []; gApply(c.raw); } } catch { /* */ }
    gLoad(!!GH.data);
    // Données fraîches sans rien toucher : nouvelle lecture toutes les 5 minutes et au retour sur l'app
    setInterval(() => { if (GH.slug && document.visibilityState === "visible") gLoad(true); }, 5 * 60e3);
    document.addEventListener("visibilitychange", () => { if (GH.slug && document.visibilityState === "visible" && Date.now() - (GH.lastLoad || 0) > 60e3) gLoad(true); });
  }
  gRender();
  gRenderCharPicker();
}
