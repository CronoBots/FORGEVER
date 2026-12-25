// Relevé d'une page « Best in Slot » de Wowhead (WoW: Forever), à coller dans la console du navigateur sur
// https://www.wowhead.com/forever/guide/classes/<classe>/<spé>/bis-gear (druide Farouche : bis-gear-dps et bis-gear-tank).
// Wowhead bloque les téléchargements automatiques (captcha) : on lit la page ouverte normalement.
// Depuis le 13/12/2026, certaines pages ont deux onglets par emplacement (« Raid BiS », « Pre-Raid BiS ») : seul celui
// d'avant raid est lu. Les autres tableaux mêlent butin de raid et pièces d'avant raid. Colonne « Rank » (légende de la page) :
// « Raid BiS » = le meilleur avec le butin de raid, « Pre-raid Technical » = le meilleur sans butin de raid, « Pre-raid
// Realistic » = le meilleur pour l'effort, « Pre-raid BiS » = les deux pièces d'avant raid sont la même. Le classement
// est celui d'avant raid : les lignes dont la source est un raid sont écartées (comptées dans « raid ») ; en tête de
// l'emplacement, Pre-raid BiS/Technical (ou « Pre-BiS » sur d'autres pages) et les pièces de l'ensemble d'avant raid de
// la page, puis Realistic, puis les autres dans l'ordre de la page (leur écart de DPS). Le butin de raid sans source
// sur la page (« Unknown ») est écarté ensuite d'après ItemsData.lua (README).
// Résultat : {"u": "<classe>/<spé>/bis-gear", "d": "<date de la page>", "slots": {"head": [id, …]}, "raid": [id, …],
// "notes": []}, 6 objets au plus par emplacement, du meilleur au moins bon ; « notes » liste les titres non reconnus.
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
  // Sources de raid : Sommet d'Hyjal, Repaire d'Onyxia, The Barrow Deeps (raid à 10, zone 16871), raids de Classic.
  // « Unknown » ne suffit pas (aussi pour des objets de donjon ou trouvés dans le monde) : le butin de raid que Wowhead
  // ne situe pas encore est écarté ensuite d'après ItemsData.lua (tools/bis_sources/README.md).
  const RAID = /hyjal summit|onyxia|barrow deeps|depths of the seasons|molten core|blackwing|zul'gurub|ahn'qiraj|naxxramas/i;
  const slots = {}, raid = [], notes = [];
  // Ensemble d'avant raid de la page (onglet « Pre-raid best options » / « Pre-Raid BiS » des ensembles, lignes
  // « Emplacement | Objet ») : ses pièces passent en tête de leur emplacement, comme les rangs Pre-raid.
  const preSet = {};
  const setPane = [...document.querySelectorAll('[id^="tab-"]')].find(e => /sets?-.*pre-?raid/i.test(e.id));
  if (setPane) for (const tr of setPane.querySelectorAll('tr')) {
    const a = tr.querySelector('td a[href*="item="]'), c = tr.querySelector('td');
    const sm = a && c && map.find(([re]) => re.test(c.innerText));
    if (sm) (preSet[sm[1]] = preSet[sm[1]] || []).push(+a.href.match(/item=(\d+)/)[1]);
  }
  for (const h of [...document.querySelectorAll('h3')].filter(h => /best in slot/i.test(h.textContent))) {
    const t = h.textContent.replace(/ for .*$/i, '');
    const m = map.find(([re]) => re.test(t));
    if (!m) { notes.push('?' + t); continue; }
    // Tableaux Rang | Objet | Source de la section. Avec des onglets « Raid BiS » / « Pre-Raid BiS » : ceux de l'onglet
    // d'avant raid seulement ; sinon le premier tableau qui suit le titre.
    const tables = [];
    for (let el = h.nextElementSibling; el && !/^H[23]$/.test(el.tagName); el = el.nextElementSibling)
      tables.push(...(el.tagName === 'TABLE' ? [el] : el.querySelectorAll('table')));
    const pane = t => { const p = t.closest('[id^="tab-"]'); return p ? p.id : ''; };
    // 25/12/2026 : les pages des chasseurs nomment leurs onglets « phase-1-bis » ou « p1-bis » (avec le butin de raid) et « pre-bis »
    const pre = tables.filter(t => /pre-?(raid|bis)/i.test(pane(t)));
    const use = pre.length ? pre : tables.filter(t => !/raid|(phase-?|p)\d-bis/i.test(pane(t))).slice(0, 1);
    if (!use.length) { notes.push('notable:' + t); continue; }
    const cur = slots[m[1]] = slots[m[1]] || [];
    for (const tr of use.flatMap(t => [...t.querySelectorAll('tr')])) {
      const a = tr.querySelector('td a[href*="item="]');
      if (!a) continue;
      const id = +a.href.match(/item=(\d+)/)[1], cells = [...tr.querySelectorAll('td')];
      const rank = (cells[0] && cells[0].innerText) || '', src = (cells[cells.length - 1] && cells[cells.length - 1].innerText) || '';
      if (RAID.test(src)) { if (!raid.includes(id)) raid.push(id); continue; }
      const p = /pre-?raid (bis|technical)|^\s*pre-?bis/i.test(rank) || (preSet[m[1]] || []).includes(id) ? 0
        : /pre-?raid realistic/i.test(rank) ? 1 : 2;
      if (!cur.some(r => r[0] === id)) cur.push([id, p]);
    }
    slots[m[1]] = cur;
  }
  for (const k in slots) slots[k] = slots[k].map((r, i) => [r[0], r[1], i]).sort((x, y) => x[1] - y[1] || x[2] - y[2])
    .map(r => r[0]).slice(0, 6);
  const d = (document.body.innerText.match(/Updated:\s*(\d{4})\/(\d{2})\/(\d{2})/) || []).slice(1).join('-');
  return JSON.stringify({ u: location.pathname.replace('/forever/guide/classes/', ''), d, slots, raid, notes });
})()
