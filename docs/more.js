"use strict";
// ---------- Plus : les pages de l'addon reprises sur le site ----------
// Données : celles que le synchroniseur envoie (guilde, personnages, HV, inventaires, rares). Les pages qui
// demandent le jeu lui-même (maître de classe, familier) le disent et renvoient vers l'addon.

const MORE = { page: null, inv: null, invAt: 0, invErr: "", ahQ: "", ahBudget: 0, ahDeals: false, ahSort: "value", invQ: "", rareKind: "all" };
const MORE_PAGES = [
  { key: "ah", ic: "💰", name: "Hôtel des ventes", sub: "Améliorations en vente, selon ton budget" },
  { key: "bags", ic: "🎒", name: "Sacs et banque", sub: "Or, place libre et objets de tes personnages" },
  { key: "rares", ic: "💀", name: "Monstres rares", sub: "Rares et trésors repérés par la guilde" },
  { key: "talents", ic: "🌳", name: "Talents", sub: "Ta répartition et le build suivi" },
  { key: "profs", ic: "🔨", name: "Métiers", sub: "Tes métiers et les artisans de la guilde" },
  { key: "progress", ic: "📈", name: "Progression", sub: "Ton score et ton iLvl jour après jour" },
  { key: "att", ic: "🔑", name: "Harmonisations", sub: "Tes accès aux donjons et raids" },
  { key: "ingame", ic: "🎮", name: "Seulement en jeu", sub: "Maître de classe, familier, liste de souhaits" },
  { key: "about", ic: "ℹ", name: "Sources", sub: "D'où viennent les données", goto: "about" },
];
const Q_NAMES = ["POOR", "COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY", "ARTIFACT"];
const AH_BUDGETS = [0, 10, 25, 50, 100, 250, 500, 1000];

function moreMe() { return GH.me && GH.data?.members?.[GH.me] || null; }
function moreNeedGuild() {
  if (GH.slug && GH.data) return "";
  return `<div class="card"><p>Ces données arrivent par la synchronisation de ta guilde.</p>
    <p class="meta">Ouvre l'onglet <a href="#" data-goto="guild">Guilde</a> une fois (le lien d'invitation ou le synchroniseur s'en charge).</p></div>`;
}
function moreMoneyHtml(c) {
  if (c == null) return "?";
  const g = Math.floor(c / 10000), s = Math.floor((c % 10000) / 100), cu = Math.floor(c % 100);
  return [g ? `${g.toLocaleString("fr")}<span class="coin g"></span>` : "", s ? `${s}<span class="coin s"></span>` : "", (!g && cu) ? `${cu}<span class="coin c"></span>` : ""].join(" ").trim() || "0";
}
const moreFold = (s) => String(s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");

// ---------- Menu ----------
function moreRender() {
  const box = $("#moreApp");
  if (!box) return;
  const p = MORE_PAGES.find((x) => x.key === MORE.page);
  if (!p) {
    box.innerHTML = `<div class="more-grid">${MORE_PAGES.map((x) => `<button type="button" class="more-tile" ${x.goto ? `data-goto="${x.goto}"` : `data-more="${x.key}"`}><span class="mi">${x.ic}</span><b>${esc(x.name)}</b><span class="meta">${esc(x.sub)}</span></button>`).join("")}</div>`;
    return;
  }
  let body = "";
  try { body = ({ ah: moreAH, bags: moreBags, rares: moreRares, talents: moreTalents, profs: moreProfs, progress: moreProgress, att: moreAtt, ingame: moreInGame }[p.key])(); }
  catch (e) { body = `<p class="down">${esc(e.message)}</p>`; }
  box.innerHTML = `<div class="more-head"><button type="button" class="btn ghost sm" data-more="">← Plus</button><h2>${p.ic} ${esc(p.name)}</h2></div>${body}`;
}
function moreRefresh() { if (document.body.dataset.tab === "more") moreRender(); }

// ---------- Hôtel des ventes ----------
function moreAH() {
  const need = moreNeedGuild(); if (need) return need;
  if (!GH.ah.length) return `<div class="card"><p>Aucun prix reçu pour l'instant.</p><p class="meta">En jeu : ouvre l'hôtel des ventes et lance le scan de l'addon (page Hôtel des ventes). Les prix arrivent ici à la synchronisation suivante, pour toute la guilde.</p></div>`;
  const m = moreMe();
  const faction = m ? (gRace(m)?.faction || null) : null;
  const rows = GH.ah.filter((r) => !faction || r.faction === (faction === 2 || faction === "Horde" ? "Horde" : faction === 1 || faction === "Alliance" ? "Alliance" : r.faction));
  const last = rows.reduce((a, r) => (r.seen_at > a ? r.seen_at : a), "");
  const today = Math.floor(Date.now() / 86400000);
  const avgOf = (r) => { const v = Object.entries(r.hist || {}).filter(([d]) => Number(d) < today).map(([, p]) => p); return v.length >= 3 ? v.reduce((a, b) => a + b, 0) / v.length : null; };
  const q = moreFold(MORE.ahQ);
  let list = [];
  if (m && !q) {
    const ctx = gCtx(m);
    for (const r of rows) {
      const it = BY_ID.get(r.item_id);
      if (!it) continue;
      const g = gGain(m, it, ctx);
      if (!g || g.g <= 0.05) continue;
      const avg = avgOf(r);
      list.push({ r, it, g, avg, deal: avg && r.price <= avg * 0.8, value: g.g / Math.max(0.01, r.price / 10000) });
    }
    const budget = MORE.ahBudget * 10000;
    if (budget) list = list.filter((x) => x.r.price <= budget);
    if (MORE.ahDeals) list = list.filter((x) => x.deal);
    list.sort(MORE.ahSort === "gain" ? (a, b) => b.g.g - a.g.g : (a, b) => b.value - a.value);
  } else if (q.length >= 2) {
    for (const r of rows) { const it = BY_ID.get(r.item_id); if (it && moreFold(it.name_fr).includes(q)) list.push({ r, it, avg: avgOf(r) }); }
    list.sort((a, b) => a.r.price - b.r.price);
  }
  const key = m ? gCtx(m).key : $("#profile").value;
  const tools = `<div class="more-tools">
    <input type="search" id="moreAhQ" placeholder="Chercher un objet en vente" value="${esc(MORE.ahQ)}">
    <select id="moreAhBudget">${AH_BUDGETS.map((b) => `<option value="${b}"${b === MORE.ahBudget ? " selected" : ""}>${b ? `Budget ${b} po` : "Budget illimité"}</option>`).join("")}</select>
    <select id="moreAhSort"><option value="value"${MORE.ahSort === "value" ? " selected" : ""}>Meilleur rapport gain / prix</option><option value="gain"${MORE.ahSort === "gain" ? " selected" : ""}>Plus gros gain</option></select>
    <label><input type="checkbox" id="moreAhDeals"${MORE.ahDeals ? " checked" : ""}> Bonnes affaires</label></div>`;
  const best = !q && list.length ? `<p>Meilleur achat${MORE.ahBudget ? ` pour ${MORE.ahBudget} po` : ""} : <b class="q-${esc(list[0].it.quality)}">${esc(list[0].it.name_fr)}</b> à ${moreMoneyHtml(list[0].r.price)}.</p>` : "";
  return `<div class="card"><p class="meta">${rows.length.toLocaleString("fr")} objets équipables vus en vente · dernier scan ${esc(ago(last))}${m ? ` · pour ${esc(gshort(m.name))} (${esc(m.spec || "")})` : " · choisis « Je suis » dans l'onglet Guilde pour voir tes améliorations"}.</p>${tools}${best}</div>
    <div class="slot">${list.slice(0, 60).map((x) => itemHtml(x.it, scoreItem(x.it, key), x.g ? { gain: x.g.g, pct: x.g.pct, note: moreAhNote(x) } : { note: moreAhNote(x) })).join("") || `<p class="meta">${q ? "Aucun objet en vente ne correspond." : "Aucune amélioration en vente pour ces réglages."}</p>`}</div>`;
}
function moreAhNote(x) {
  const parts = [`${moreMoneyHtml(x.r.price)} · ${x.r.qty} en vente`];
  if (x.avg) parts.push(`moyenne ${moreMoneyHtml(Math.round(x.avg))}`);
  if (x.deal) parts.push(`<b class="up">bonne affaire</b>`);
  if (x.value) parts.push(`${fmt(x.value, 1)} / po`);
  return parts.join(" · ");
}

// ---------- Sacs et banque ----------
async function moreLoadInv() {
  let account = null;
  try { account = localStorage.getItem("wf_account"); } catch { /* */ }
  if (!account) { MORE.invErr = "Ouvre le site avec ton lien personnel (synchronisation) : seuls tes propres sacs sont visibles."; MORE.inv = []; moreRefresh(); return; }
  try {
    const j = await gCall({ action: "inv_get", slug: GH.slug, code: GH.code, account });
    MORE.inv = j.inv || []; MORE.invAt = Date.now(); MORE.invErr = j.error || "";
  } catch (e) { MORE.invErr = e.message; MORE.inv = MORE.inv || []; }
  moreRefresh();
}
function moreItemName(id, names) {
  const n = names?.[id];
  const it = BY_ID.get(Number(id));
  return { name: n?.[0] || it?.name_fr || `Objet n° ${id}`, q: Q_NAMES[n?.[1] ?? -1] || it?.quality || "COMMON", it };
}
function moreBags() {
  const need = moreNeedGuild(); if (need) return need;
  if (!MORE.inv || Date.now() - MORE.invAt > 120000) { if (!MORE.loadingInv) { MORE.loadingInv = true; moreLoadInv().finally(() => { MORE.loadingInv = false; }); } }
  if (!MORE.inv) return `<p class="meta"><span class="spinner"></span> Chargement de tes inventaires…</p>`;
  if (MORE.invErr && !MORE.inv.length) return `<div class="card"><p>${esc(MORE.invErr)}</p></div>`;
  if (!MORE.inv.length) return `<div class="card"><p>Aucun inventaire reçu.</p><p class="meta">L'addon note les sacs de chaque personnage à la connexion, et la banque quand tu l'ouvres. Ils arrivent ici à la synchronisation suivante.</p></div>`;
  const chars = MORE.inv.slice().sort((a, b) => (b.data.level || 0) - (a.data.level || 0));
  const total = chars.reduce((a, c) => a + (c.data.money || 0), 0);
  const q = moreFold(MORE.invQ);
  let found = "";
  if (q.length >= 2) {
    const hits = [];
    for (const c of chars) {
      for (const [where, label] of [["bags", "sacs"], ["bank", "banque"], ["worn", "porté"]]) {
        for (const [id, n] of Object.entries(c.data[where] || {})) {
          const x = moreItemName(id, c.data.names);
          if (moreFold(x.name).includes(q)) hits.push({ c, id, n, x, label });
        }
      }
    }
    found = `<div class="card"><h3>Résultats</h3>${hits.length ? `<div class="g-list">${hits.slice(0, 80).map((h) => `<div class="g-row${h.x.it ? " item-link" : ""}"${h.x.it ? ` data-id="${h.x.it.id}"` : ""}>${h.x.it ? iconHtml(h.x.it, "sm") : `<span class="ico sm ph"></span>`}<div class="g-mid"><div class="n q-${esc(h.x.q)}">${esc(h.x.name)}</div><div class="s"><span style="color:${gcls(h.c.data.cls)[1]}">${esc(h.c.name)}</span> · ${h.label}</div></div><div class="r">×${h.n}</div></div>`).join("")}</div>` : `<p class="meta">Aucun objet trouvé.</p>`}</div>`;
  }
  return `<div class="card"><div class="more-tools"><input type="search" id="moreInvQ" placeholder="Chercher un objet sur tous tes personnages" value="${esc(MORE.invQ)}"></div>
      <p>Or total : <b>${moreMoneyHtml(total)}</b> sur ${chars.length} personnage${chars.length > 1 ? "s" : ""}.</p></div>
    ${found}
    ${chars.map((c) => {
      const d = c.data;
      const list = (where) => Object.entries(d[where] || {}).map(([id, n]) => ({ id, n, ...moreItemName(id, d.names) })).sort((a, b) => a.name.localeCompare(b.name, "fr"));
      const block = (where, label) => { const l = list(where); return l.length ? `<details><summary>${label} (${l.length})</summary><div class="g-list">${l.map((x) => `<div class="g-row${x.it ? " item-link" : ""}"${x.it ? ` data-id="${x.it.id}"` : ""}>${x.it ? iconHtml(x.it, "sm") : `<span class="ico sm ph"></span>`}<div class="g-mid"><div class="n q-${esc(x.q)}">${esc(x.name)}</div></div><div class="r">×${x.n}</div></div>`).join("")}</div></details>` : ""; };
      return `<div class="card"><h3 style="color:${gcls(d.cls)[1]}">${esc(c.name)} <span class="meta">niv. ${d.level ?? "?"}</span></h3>
        <p>${moreMoneyHtml(d.money)} · sacs : ${d.free ?? "?"} / ${d.size ?? "?"} libres${d.bankSize ? ` · banque : ${d.bankFree} / ${d.bankSize} libres` : " · banque pas encore vue"}</p>
        <p class="meta">Sacs vus ${esc(ago(d.t ? new Date(d.t * 1000) : null))}${d.bankT ? ` · banque vue ${esc(ago(new Date(d.bankT * 1000)))}` : ""}</p>
        ${block("bags", "Sacs")}${block("bank", "Banque")}${block("worn", "Porté")}</div>`;
    }).join("")}`;
}

// ---------- Monstres rares ----------
function moreRares() {
  const need = moreNeedGuild(); if (need) return need;
  const list = GH.rares.filter((r) => MORE.rareKind === "all" || r.kind === MORE.rareKind);
  const chips = [["all", "Tout"], ["rare", "Rares"], ["treasure", "Trésors"]].map(([k, l]) => `<button type="button" class="g-chip${MORE.rareKind === k ? " on" : ""}" data-rare="${k}">${l}</button>`).join("");
  if (!GH.rares.length) return `<div class="card"><p>Aucun rare ni trésor repéré pour l'instant.</p><p class="meta">L'addon les détecte tout seul (plaques, cible, carte) chez chaque membre ; ils arrivent ici à la synchronisation.</p></div>`;
  return `<div class="g-chips">${chips}</div><div class="card"><div class="g-list">${list.map((r) => `<div class="g-row"><span class="mi">${r.kind === "rare" ? "💀" : "💎"}</span><div class="g-mid"><div class="n">${esc(r.name)}${r.cls && r.cls !== "rare" ? ` <span class="badge tag">${esc(r.cls === "rareelite" ? "rare élite" : r.cls)}</span>` : ""}</div>
      <div class="s">${esc(r.zone || "?")}${r.x != null ? ` · ${fmt(r.x, 1)}, ${fmt(r.y, 1)}` : ""}${r.who ? ` · vu par ${esc(gshort(r.who))}` : ""}${r.n > 1 ? ` · ${r.n} fois` : ""}</div></div><div class="r meta">${esc(ago(r.seen_at))}</div></div>`).join("")}</div></div>`;
}

// ---------- Talents ----------
function moreTalents() {
  const exp = ($("#exportCode")?.value || "").trim();
  let d = null;
  try { d = exp ? parseExport(exp) : null; } catch { d = null; }
  if (!d) return `<div class="card"><p>Importe ton personnage (onglet <a href="#" data-goto="char">Perso</a>) pour voir tes talents.</p></div>`;
  const others = GH.data ? Object.values(GH.data.members).filter((m) => m.class === d.cls && m.name !== GH.me) : [];
  const splits = others.map((m) => { const c = GH.chars.find((x) => x.name === m.name); const f = c ? (c.export.split("|")[9] || "").split(";") : []; return /^\d+\/\d+\/\d+$/.test(f[0] || "") ? { m, split: f[0], build: f[1] } : null; }).filter(Boolean);
  return `${talentsHtml(d.talents, d.level) || `<div class="card"><p>Pas encore de talents dans ton export.</p><p class="meta">Mets l'addon à jour et relance le jeu : les talents partent avec la synchronisation suivante.</p></div>`}
    <div class="card"><h3>Dans l'addon</h3><p>La page <b>Talents</b> propose les builds conseillés pour ta classe (montée de niveau, donjon et raid, soins, tank, JcJ), point par point et par niveau, et remplit ton plan d'un clic.</p>
    <p class="meta">Sources : <a href="https://foreverdb.net" target="_blank" rel="noopener">ForeverDB</a>, vérifiés sur l'arbre de talents de ton jeu.</p></div>
    ${splits.length ? `<div class="card"><h3>Les autres ${esc(CLASS_FR[d.cls] || d.cls)}s de la guilde</h3><div class="g-list">${splits.map((x) => `<div class="g-row"><div class="g-mid"><div class="n" style="color:${gcls(x.m.class)[1]}">${esc(gshort(x.m.name))}</div><div class="s">${esc(x.build || "")}</div></div><div class="r"><b>${esc(x.split)}</b></div></div>`).join("")}</div></div>` : ""}`;
}

// ---------- Métiers ----------
function moreProfs() {
  const need = moreNeedGuild(); if (need) return need;
  const m = moreMe();
  const mine = m ? `<div class="card"><h3>Tes métiers (${esc(gshort(m.name))})</h3>${m.profs.length ? `<div class="g-list">${m.profs.map((p) => {
    const cap = p.r >= 300 ? 300 : p.r >= 225 ? 300 : p.r >= 150 ? 225 : p.r >= 75 ? 150 : 75;
    const n = (m.recipes[p.n] || []).length;
    return `<div class="g-row"><div class="g-mid"><div class="n">${esc(p.n)}</div><div class="g-bar"><i style="width:${Math.round(Math.min(1, p.r / 300) * 100)}%"></i></div><div class="s">${n ? `${n} recettes connues` : "recettes : ouvre le métier en jeu pour les partager"}</div></div><div class="r"><b>${p.r}</b> / ${cap}</div></div>`;
  }).join("")}</div>` : `<p class="meta">Aucun métier reçu.</p>`}
    <p class="meta">Les recettes à apprendre chez le maître, chez les vendeurs ou sur les monstres sont dans l'addon (page Métiers) : elles dépendent de ce que ton personnage connaît en jeu.</p></div>` : `<div class="card"><p>Choisis « Je suis » dans l'onglet Guilde pour voir tes métiers.</p></div>`;
  return `${mine}<div class="card"><p>Qui sait fabriquer quoi, et les commandes : onglet <a href="#" data-goto="guild" data-gview="crafts">Guilde → Métiers</a>.</p></div>`;
}

// ---------- Progression ----------
function moreProgress() {
  const need = moreNeedGuild(); if (need) return need;
  const m = moreMe();
  if (!m) return `<div class="card"><p>Choisis « Je suis » dans l'onglet Guilde.</p></div>`;
  const pts = GH.history.map((h) => ({ day: h.day, v: h.summary?.[m.name] })).filter((x) => x.v);
  const chart = (label, idx, unit, dec) => {
    if (pts.length < 2) return "";
    const vals = pts.map((p) => p.v[idx]);
    const lo = Math.min(...vals), hi = Math.max(...vals), span = hi - lo || 1;
    const W = 320, H = 110, P = 8;
    const xy = vals.map((v, i) => [P + (i / (vals.length - 1)) * (W - 2 * P), H - P - ((v - lo) / span) * (H - 2 * P)]);
    return `<div class="card"><h3>${label} : ${fmt(vals[vals.length - 1], dec)}${unit}</h3>
      <svg viewBox="0 0 ${W} ${H}" class="more-chart" role="img" aria-label="${esc(label)}"><polyline fill="none" stroke="currentColor" stroke-width="2" points="${xy.map((p) => p.join(",")).join(" ")}"/>${xy.map((p) => `<circle cx="${p[0]}" cy="${p[1]}" r="2.5" fill="currentColor"/>`).join("")}</svg>
      <p class="meta">${esc(pts[0].day)} → ${esc(pts[pts.length - 1].day)} · de ${fmt(lo, dec)} à ${fmt(hi, dec)}${unit}</p></div>`;
  };
  return `<div class="card"><p><b style="color:${gcls(m.class)[1]}">${esc(gshort(m.name))}</b> · niveau ${m.level} · iLvl ${fmt(m.ilvl, 1)} · <b>${fmt(m.pct, 0)} %</b> du meilleur possible en jeu</p>
    <p class="meta">Un point par jour de synchronisation de la guilde. Le détail emplacement par emplacement est dans l'onglet <a href="#" data-goto="char">Perso</a>.</p></div>
    ${chart("Part du meilleur possible", 2, " %", 0)}${chart("iLvl moyen", 1, "", 1)}${chart("Accès obtenus", 3, "", 0)}
    ${pts.length < 2 ? `<p class="meta">La courbe apparaît après deux jours de synchronisation.</p>` : ""}`;
}

// ---------- Harmonisations ----------
function moreAtt() {
  const need = moreNeedGuild(); if (need) return need;
  const m = moreMe();
  if (!m) return `<div class="card"><p>Choisis « Je suis » dans l'onglet Guilde.</p></div>`;
  return `<div class="card"><h3>Tes accès (${esc(gshort(m.name))})</h3><div class="g-list">${GATT.map((a, i) => {
    const ok = m.att[i] === "1", step = m.steps[i] || 0;
    return `<div class="g-row"><span class="mi">${a.raid ? "🐉" : "🗝"}</span><div class="g-mid"><div class="n">${esc(a.name)}</div><div class="s">${ok ? `<span class="up">fait</span>` : step ? `<span class="warnc">étape ${step}</span>` : `<span class="down">à faire</span>`}</div></div></div>`;
  }).join("")}</div><p class="meta">La chaîne de quêtes étape par étape est dans l'addon (page Harmonisations). Toute la guilde : onglet <a href="#" data-goto="guild" data-gview="att">Guilde → Accès</a>.</p></div>`;
}

// ---------- Seulement en jeu ----------
function moreInGame() {
  return `<div class="card"><p>Ces pages de l'addon lisent ton personnage directement dans le jeu, à l'instant :</p><ul>
    <li><b>Maître de classe</b> : les sorts que tu ne connais pas encore et leur coût.</li>
    <li><b>Familier</b> (chasseur) : son état, ses techniques et celles du dresseur de familiers.</li>
    <li><b>Liste de souhaits</b> : alerte quand tu ramasses un objet suivi.</li>
    <li><b>Réglages</b> de l'addon.</li></ul>
    <p class="meta">En jeu : <code>/wfo</code>, puis la page voulue dans le menu de gauche.</p></div>`;
}

// ---------- Événements ----------
document.addEventListener("click", (e) => {
  const t = e.target.closest("[data-more]");
  if (t && t.closest("#tab-more")) { MORE.page = t.dataset.more || null; moreRender(); window.scrollTo(0, 0); return; }
  const r = e.target.closest("[data-rare]");
  if (r) { MORE.rareKind = r.dataset.rare; moreRender(); return; }
  const gv = e.target.closest("[data-gview]");
  if (gv && typeof gRender === "function") { GH.view = gv.dataset.gview; setTimeout(gRender, 0); }
});
document.addEventListener("input", (e) => {
  const id = e.target.id;
  if (id === "moreAhQ") { MORE.ahQ = e.target.value; clearTimeout(MORE.t); MORE.t = setTimeout(() => { moreRender(); const i = $("#moreAhQ"); if (i) { i.focus(); i.setSelectionRange(i.value.length, i.value.length); } }, 300); }
  if (id === "moreInvQ") { MORE.invQ = e.target.value; clearTimeout(MORE.t); MORE.t = setTimeout(() => { moreRender(); const i = $("#moreInvQ"); if (i) { i.focus(); i.setSelectionRange(i.value.length, i.value.length); } }, 300); }
});
document.addEventListener("change", (e) => {
  const id = e.target.id;
  if (id === "moreAhBudget") { MORE.ahBudget = Number(e.target.value) || 0; moreRender(); }
  if (id === "moreAhSort") { MORE.ahSort = e.target.value; moreRender(); }
  if (id === "moreAhDeals") { MORE.ahDeals = e.target.checked; moreRender(); }
});
document.addEventListener("DOMContentLoaded", () => {
  document.querySelector('.tab[data-tab="more"]')?.addEventListener("click", () => setTimeout(moreRender, 0));
  if (localStorage.getItem("wf_tab") === "more") setTimeout(moreRender, 50);
});
