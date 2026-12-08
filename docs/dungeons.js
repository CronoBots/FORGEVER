// WOWFOREVER — onglet Donjons : chaque donjon et raid (niveaux, ouverture, butin boss par boss, quêtes) et objets
// des prochaines mises à jour, avec le gain pour TON personnage (onglet Perso importé) ou le score de ta spé.
// Niveaux : guide des donjons de Classic ; nouveaux donjons de Forever : liste officielle de Blizzard.
// Ouvertures : annonce officielle de Blizzard (raids le 10 décembre 2026 à 0 h 01, heure de Paris :
// news.blizzard.com/fr-fr/article/24320506).

const DG_INFO = {
  2437: [13, 18, 5], 16919: [13, 18, 5], 16611: [15, 20, 5], 718: [17, 24, 5], 1581: [17, 26, 5], 209: [22, 30, 5],
  16732: [24, 29, 5], 719: [24, 32, 5], 717: [24, 32, 5], 16544: [28, 33, 5], 721: [29, 38, 5], 491: [29, 38, 5],
  796: [34, 45, 5], 16550: [35, 40, 5], 722: [37, 46, 5], 16842: [40, 45, 5], 1337: [41, 51, 5], 1176: [44, 54, 5],
  2100: [46, 55, 5], 16620: [48, 53, 5], 1477: [50, 56, 5], 1584: [52, 60, 5], 1583: [55, 60, 5], 2557: [55, 60, 5],
  16554: [55, 60, 5], 2017: [58, 60, 5], 2057: [58, 60, 5], 16667: [58, 60, 5],
  2159: [60, 60, 40], 2717: [60, 60, 40], 2677: [60, 60, 40], 1977: [60, 60, 20], 3429: [60, 60, 20], 3428: [60, 60, 40], 3456: [60, 60, 40],
};
const DG_ANNOUNCED = [
  { name: "Profondeurs des Saisons", size: 10, date: "2026-12-09", where: "Mont Hyjal" },
  { name: "Sommet d'Hyjal", size: 20, date: "2026-12-09", where: "Mont Hyjal" },
];
// Noms français absents de l'API (zones propres à Forever)
const DG_NAME = { 16667: "La terrasse du Façonneur" };
const DG = { filter: "level", zone: null, mine: false, upMine: true };

// Gain de l'objet sur l'équipement du personnage importé (ensembles et plafond de toucher compris)
function dgGain(it) {
  const cur = analyze.curCfg, key = $("#profile").value, cls = profileClass(), lvl = Number($("#maxlvl").value) || 60;
  if (!cur || analyze.curKey !== key || !it) return null;
  if (!canUse(it, cls)) return null;
  if (!DG.base || DG.base.cfg !== cur || DG.base.key !== key) DG.base = { cfg: cur, key, score: cfgScore(cur, key).score };
  const base = DG.base.score;
  let best = null;
  for (const [k, si, slotId] of CFG) {
    const slot = si == null ? MH_SLOT : SLOTS[si];
    if (!fitsSlot(it, slot, cls, lvl)) continue;
    if (k === "oh" && cur.mh?.inventory_type === "TWOHWEAPON") continue;
    if (cur[k]?.id === it.id) return { g: 0, pct: 0, worn: true };
    const cfg = { ...cur, [k]: it };
    if (k === "mh" && it.inventory_type === "TWOHWEAPON") cfg.oh = null;
    const g = cfgScore(cfg, key).score - base;
    if (!best || g > best.g) best = { g, pct: base > 0 ? (g / base) * 100 : 100 };
  }
  return best;
}

function dgInstances() {
  const z = new Map();
  for (const it of ITEMS) {
    for (const s of it.sources || []) {
      const zid = s.zid;
      if (!zid || !DG_INFO[zid] || (s.t !== "drop" && s.t !== "quest")) continue;
      if (!z.has(zid)) z.set(zid, { zid, name: DG_NAME[zid] || nameFr("zone", zid, s.z), info: DG_INFO[zid], bosses: new Map(), quests: new Map(), ids: new Set(), live: false, date: null });
      const x = z.get(zid);
      const bucket = s.t === "drop" ? x.bosses : x.quests;
      const k = s.t === "drop" ? (s.nid ? nameFr("npc", s.nid, s.n) : s.n) || "Monstres de l'instance" : (s.qid ? nameFr("quest", s.qid, s.n) : s.n || "Quête");
      if (!bucket.has(k)) bucket.set(k, new Map());
      bucket.get(k).set(it.id, it);
      x.ids.add(it.id);
      if (it.live) x.live = true;
      else if (it.available_from && (!x.date || it.available_from < x.date)) x.date = it.available_from;
    }
  }
  return [...z.values()].sort((a, b) => (a.info[2] > 5) - (b.info[2] > 5) || a.info[0] - b.info[0] || a.name.localeCompare(b.name, "fr"));
}

function dgRow(it, x) {
  const badge = isUpcoming(it) ? ` <span class="badge soon">dès le ${esc(fmtDate(it.available_from))}</span>`
    : !it.live ? ` <span class="badge off">prochaine mise à jour</span>` : "";
  const usable = canUse(it, profileClass());
  const gain = x && !x.worn && x.g > 0.05 ? `<span class="up">+${fmt(x.pct, 1)} %</span>` : x?.worn ? `<span class="meta">porté</span>` : "";
  return `<div class="pitem item-link${usable ? "" : " dim"}" data-id="${it.id}">${iconHtml(it, "sm")}<span><span class="q-${esc(it.quality)}">${esc(it.name_fr)}</span>${badge}<br>
    <span class="meta">niv. ${it.required_level || 1} · iLvl ${it.item_level ?? "?"} · ${esc(subclassName(it) || "")}${usable ? "" : " · pas pour ta classe"}</span></span>${gain}</div>`;
}

function dgListHtml() {
  const lvl = Number($("#maxlvl").value) || 60;
  const inst = dgInstances();
  const hasChar = !!analyze.curCfg;
  const chips = [["level", "À mon niveau"], ["d", "Donjons"], ["r", "Raids"], ["soon", "À venir"]].map(([k, l]) =>
    `<button type="button" class="g-chip${DG.filter === k ? " on" : ""}" data-dg-filter="${k}">${l}</button>`).join("");
  if (DG.filter === "soon") return `<nav class="g-chips">${chips}</nav>` + dgUpcomingHtml();
  const rows = inst.filter((x) => {
    const raid = x.info[2] > 5;
    if (DG.filter === "level") return x.live && lvl >= x.info[0] - 3 && lvl <= x.info[1] + 3;
    if (DG.filter === "d") return !raid;
    return raid;
  }).map((x) => {
    let ups = 0;
    if (hasChar) for (const id of x.ids) { const g = dgGain(BY_ID.get(id)); if (g && !g.worn && g.g > 0.05) ups++; }
    const raid = x.info[2] > 5;
    const status = x.live ? `niv. ${x.info[0] === x.info[1] ? x.info[0] : `${x.info[0]}-${x.info[1]}`} · ${x.info[2]} joueurs`
      : x.date ? `<span class="badge soon">dès le ${esc(fmtDate(x.date))}</span>` : `<span class="badge off">prochaine mise à jour</span>`;
    return `<button type="button" class="dg-inst" data-dg-zone="${x.zid}"><span class="dg-ic">${raid ? "🐉" : "🏰"}</span>
      <span class="dg-b"><b>${esc(x.name)}</b><br><span class="meta">${status} · ${x.ids.size} objets · ${x.quests.size} quête${x.quests.size > 1 ? "s" : ""}</span></span>
      ${hasChar ? `<span class="${ups ? "up" : "meta"}">${ups ? `${ups} amélio.` : "—"}</span>` : ""}</button>`;
  });
  if (DG.filter === "r") {
    for (const a of DG_ANNOUNCED) rows.push(`<div class="dg-inst"><span class="dg-ic">🐉</span><span class="dg-b"><b>${esc(a.name)}</b><br>
      <span class="meta"><span class="badge soon">dès le ${esc(fmtDate(a.date))}</span> · ${a.size} joueurs · ${esc(a.where)} · butin pas encore publié dans les fichiers du jeu</span></span></div>`);
  }
  return `<nav class="g-chips">${chips}</nav>
    ${hasChar ? "" : `<p class="meta">Importe ton personnage (onglet <a href="#" data-goto="char">Perso</a>) pour voir combien d'objets t'améliorent dans chaque instance.</p>`}
    <div class="dg-list">${rows.join("") || `<p class="meta">Aucune instance ${DG.filter === "level" ? `autour du niveau ${lvl}` : ""}.</p>`}</div>`;
}

function dgZoneHtml(zid) {
  const x = dgInstances().find((z) => z.zid === zid);
  if (!x) { DG.zone = null; return dgListHtml(); }
  const group = (title, map, icon) => [...map].map(([name, items]) => {
    let list = [...items.values()].map((it) => ({ it, x: dgGain(it) }));
    if (DG.mine) list = list.filter((r) => r.x && !r.x.worn && r.x.g > 0.05);
    if (!list.length) return "";
    list.sort((a, b) => (b.x?.g ?? -1e9) - (a.x?.g ?? -1e9) || (b.it.item_level || 0) - (a.it.item_level || 0));
    return `<details class="place"${list.some((r) => r.x && r.x.g > 0.05) ? " open" : ""}><summary><span class="pi">${icon}</span><span class="pl">${esc(name)}</span><span class="pn">${list.length}</span></summary>
      ${list.map((r) => dgRow(r.it, r.x)).join("")}</details>`;
  }).join("");
  const bosses = group("Boss", x.bosses, "💀"), quests = group("Quêtes", x.quests, "❗");
  const info = x.info;
  return `<div class="card"><button type="button" class="btn ghost sm" data-dg-back>← Toutes les instances</button>
    <h2>${info[2] > 5 ? "🐉" : "🏰"} ${esc(x.name)}</h2>
    <p class="meta">Niveau ${info[0] === info[1] ? info[0] : `${info[0]} à ${info[1]}`} · ${info[2]} joueurs · ${x.live ? "ouvert" : x.date ? `ouvre le ${esc(fmtDate(x.date))}` : "prochaine mise à jour (date non annoncée)"}</p>
    <label class="meta"><input type="checkbox" data-dg-mine${DG.mine ? " checked" : ""}> Seulement ce qui m'améliore${analyze.curCfg ? "" : " (importe ton personnage)"}</label>
    ${bosses ? `<h3>Butin des boss</h3>${bosses}` : ""}
    ${quests ? `<h3>Quêtes et récompenses</h3>${quests}` : ""}
    ${!bosses && !quests ? `<p class="meta">Rien ${DG.mine ? "qui t'améliore " : ""}ici.</p>` : ""}</div>`;
}

function dgUpcomingHtml() {
  const cls = profileClass(), key = $("#profile").value;
  const soon = ITEMS.filter((it) => !it.live && it.avail_phase && canUse(it, cls) && it.inventory_type && it.inventory_type !== "NON_EQUIP")
    .map((it) => ({ it, x: dgGain(it), s: scoreItem(it, key) }));
  const hasChar = !!analyze.curCfg;
  const list = DG.upMine && hasChar ? soon.filter((r) => r.x && r.x.g > 0.05) : soon;
  const groups = new Map();
  for (const r of list) {
    const k = r.it.available_from && r.it.avail_phase === 1 ? r.it.available_from : "later";
    if (!groups.has(k)) groups.set(k, []);
    groups.get(k).push(r);
  }
  const keys = [...groups.keys()].sort((a, b) => (a === "later") - (b === "later") || a.localeCompare(b));
  const body = keys.map((k) => {
    const rows = groups.get(k).sort((a, b) => (b.x?.g ?? 0) - (a.x?.g ?? 0) || b.s - a.s).slice(0, 80);
    return `<h3>${k === "later" ? "Prochaine mise à jour (date non annoncée)" : `Ouverture le ${esc(fmtDate(k))}`} <span class="meta">${groups.get(k).length}</span></h3>
      <div class="g-list">${rows.map((r) => dgRow(r.it, r.x)).join("")}</div>`;
  }).join("");
  return `<div class="card"><h3>⏳ Objets des prochaines mises à jour</h3>
    <p class="meta">Objets déjà présents dans les fichiers du jeu mais pas encore obtenables, que ta classe pourra porter.${hasChar ? " En vert : le gain sur ton équipement actuel." : " Importe ton personnage pour voir le gain sur ton équipement."}</p>
    ${hasChar ? `<label class="meta"><input type="checkbox" data-dg-upmine${DG.upMine ? " checked" : ""}> Seulement mes améliorations</label>` : ""}
    ${body || `<p class="meta">Rien d'annoncé qui t'améliore pour l'instant.</p>`}</div>`;
}

function renderDungeons() {
  const out = $("#dungeonApp");
  if (!out || !ITEMS.length) return;
  out.innerHTML = DG.zone ? dgZoneHtml(DG.zone) : dgListHtml();
}

function dungeonsInit() {
  const out = $("#dungeonApp");
  if (!out) return;
  out.addEventListener("click", (ev) => {
    const f = ev.target.closest("[data-dg-filter]");
    if (f) { DG.filter = f.dataset.dgFilter; DG.zone = null; renderDungeons(); return; }
    const z = ev.target.closest("[data-dg-zone]");
    if (z) { DG.zone = Number(z.dataset.dgZone); renderDungeons(); out.scrollIntoView({ block: "start" }); return; }
    if (ev.target.closest("[data-dg-back]")) { DG.zone = null; renderDungeons(); return; }
  });
  out.addEventListener("change", (ev) => {
    if (ev.target.matches("[data-dg-mine]")) { DG.mine = ev.target.checked; renderDungeons(); }
    if (ev.target.matches("[data-dg-upmine]")) { DG.upMine = ev.target.checked; renderDungeons(); }
  });
  renderDungeons();
}
