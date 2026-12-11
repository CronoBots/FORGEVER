// Relevé d'une page « Gear and Best in Slot » d'Icy Veins (WoW: Forever), à coller dans la console du navigateur sur
// une adresse de icy-veins.json. Le site refuse les téléchargements automatiques : on lit la page ouverte normalement.
// Résultat : la date de la page, puis les objets de chaque titre dans l'ordre de la page (listes complètes, listes
// abordables, puis options par emplacement). Enchantements, livres et monnaies à écarter ; les listes « Raid » encore
// vides ne contiennent que des remarques.
(() => {
  const main = document.querySelector('main');
  const date = (main.innerText.match(/Last Updated:\s*([^\n(]+)/i) || [])[1];
  const out = ['page du ' + date];
  for (const n of main.querySelectorAll('h2, h3, h4, a[data-iv-tooltip]')) {
    if (n.tagName !== 'A') { out.push('# ' + n.textContent.trim()); continue; }
    const m = n.getAttribute('data-iv-tooltip').match(/item\/(\d+)/);
    if (m) out.push(m[1] + ' ' + n.textContent.trim());
  }
  return out.join('\n');
})()
