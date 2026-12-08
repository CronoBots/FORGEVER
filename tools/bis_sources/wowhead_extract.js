// Relevé d'une page « Best in Slot » de Wowhead (WoW: Forever), à coller dans la console du navigateur sur
// https://www.wowhead.com/forever/guide/classes/<classe>/<spé>/bis-gear (druide Farouche : bis-gear-dps et bis-gear-tank).
// Wowhead bloque les téléchargements automatiques (captcha) : on lit la page ouverte normalement.
// Résultat : {"u": "<classe>/<spé>/bis-gear", "slots": {"head": [id, …]}, "notes": []}, 6 objets au plus par
// emplacement, du meilleur au moins bon ; « notes » liste les titres non reconnus.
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
    // Tableau Rang | Objet | Source qui suit le titre
    let el = h.nextElementSibling;
    while (el && el.tagName !== 'TABLE' && !/^H[23]$/.test(el.tagName)) {
      const inner = el.querySelector && el.querySelector('table');
      if (inner) { el = inner; break; }
      el = el.nextElementSibling;
    }
    if (!el || el.tagName !== 'TABLE') { notes.push('notable:' + t); continue; }
    const ids = [...el.querySelectorAll('tr')].map(tr => {
      const a = tr.querySelector('td a[href*="item="]');
      return a ? +a.href.match(/item=(\d+)/)[1] : null;
    }).filter(Boolean);
    const cur = slots[m[1]] = slots[m[1]] || [];
    for (const i of ids) if (!cur.includes(i) && cur.length < 6) cur.push(i);
  }
  return JSON.stringify({ u: location.pathname.replace('/forever/guide/classes/', ''), slots, notes });
})()
