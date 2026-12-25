// Relevé du classement « avec le butin de raid » d'une page « Best in Slot » de Wowhead (WoW: Forever), à coller dans la
// console du navigateur sur une adresse de wowhead.json (comme wowhead_extract.js, qui lit l'avant raid).
// Pour chaque emplacement : l'onglet « Raid BiS » quand la page sépare raid et avant raid, sinon le tableau unique de
// la section, qui range tout ensemble (colonne « Rank » : Raid BiS, BiS, Great, Good, Optional, Pre-raid…). Les lignes
// sont prises dans l'ordre de la page, du meilleur au moins bon ; 8 objets au plus par emplacement.
// Résultat : {"u": "<classe>/<spé>/bis-gear", "d": "<date de la page>", "slots": {"head": [id, …]}, "notes": []}
(() => {
  if (/not found|page not found/i.test(document.title) || !document.querySelector('h3'))
    return JSON.stringify({ url: location.pathname, missing: document.title.slice(0, 50) });
  const map = [
    [/two[- ]hand/i, 'twohand'], [/off[- ]?hand|shield|held/i, 'offhand'],
    [/wand|ranged|bow|gun|crossbow|relic|idol|totem|libram|thrown/i, 'ranged'],
    [/one[- ]hand|main[- ]hand|weapon/i, 'mainhand'], [/head|helm/i, 'head'], [/shoulder/i, 'shoulders'],
    [/back|cloak/i, 'back'], [/chest/i, 'chest'], [/wrist|bracer/i, 'wrist'], [/hand|glove/i, 'hands'],
    [/waist|belt/i, 'waist'], [/leg/i, 'legs'], [/feet|foot|boot/i, 'feet'], [/neck/i, 'neck'],
    [/ring|finger/i, 'finger'], [/trinket/i, 'trinket'],
  ];
  const slots = {}, notes = [];
  for (const h of [...document.querySelectorAll('h3')].filter(h => /best in slot/i.test(h.textContent))) {
    const t = h.textContent.replace(/ for .*$/i, '');
    const m = map.find(([re]) => re.test(t));
    if (!m) { notes.push('?' + t); continue; }
    const tables = [];
    for (let el = h.nextElementSibling; el && !/^H[23]$/.test(el.tagName); el = el.nextElementSibling)
      tables.push(...(el.tagName === 'TABLE' ? [el] : el.querySelectorAll('table')));
    const pane = t => { const p = t.closest('[id^="tab-"]'); return p ? p.id : ''; };
    // 25/12/2026 : onglets « phase-1-bis » ou « p1-bis » (raid) et « pre-bis » (avant raid) des pages des chasseurs
    const raid = tables.filter(t => /raid|(phase-?|p)\d-bis/i.test(pane(t)) && !/pre-?(raid|bis)/i.test(pane(t)));
    // (Survie : onglets « full melee » / « melee weaving » ; l'addon suit le tissage, HUNTER_SV_WEAVE)
    const weave = tables.filter(t => /weav/i.test(pane(t)));
    const use = raid.length ? raid : weave.length ? weave : tables.filter(t => !pane(t)).slice(0, 1);
    if (!use.length) { notes.push('notable:' + t); continue; }
    const cur = slots[m[1]] = slots[m[1]] || [];
    for (const tr of use.flatMap(t => [...t.querySelectorAll('tr')])) {
      const a = tr.querySelector('td a[href*="item="]');
      if (!a) continue;
      const id = +a.href.match(/item=(\d+)/)[1];
      if (!cur.includes(id) && cur.length < 8) cur.push(id);
    }
  }
  const d = (document.body.innerText.match(/Updated:\s*(\d{4})\/(\d{2})\/(\d{2})/) || []).slice(1).join('-');
  return JSON.stringify({ u: location.pathname.replace(/^\/forever\/guide\/classes\//, ''), d, slots, notes });
})()
