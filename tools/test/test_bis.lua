-- Module BiS (24/12/2026) : le meilleur équipement de chaque classe et de chaque spé, en tableau par emplacement.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local hub

-- 1. Le calcul : toutes les spés, toutes les listes
check("module chargé : le calcul est là", ns.BisBoard ~= nil)
check("ns:BisSpecs (infobulle) toujours là", type(ns.BisSpecs) == "function")
local specs, bad, empty, slow = 0, nil, nil, 0
local slowKey, slowList, ref = nil, nil, nil
local times = {}
-- (l'horloge de Windows compte aussi le temps pris par les autres tests lancés en même temps : une boucle témoin,
-- mesurée au même moment, dit de combien la machine est ralentie)
local function witness() local t = os.clock(); local x = 0; for i = 1, 3000000 do x = x + i % 7 end return os.clock() - t end
ref = witness()
for key, p in pairs(ns.PROFILES) do
  if p.class then
    specs = specs + 1
    for _, l in ipairs(ns.BIS_LISTS) do
      local t = os.clock()
      local b = ns.BisBoard(key, l[1])
      local took = os.clock() - t
      if took > slow then slow, slowKey, slowList = took, key, l[1] end
      times[#times + 1] = took
      if #b.rows == 0 and l[1] ~= "pvp" then empty = key .. " " .. l[1] end
      for _, r in ipairs(b.rows) do
        local seen = {}
        if #r.items == 0 or #r.items > 5 then bad = key .. " " .. l[1] .. " " .. r.slot .. " : " .. #r.items .. " objets" end
        for _, e in ipairs(r.items) do
          if seen[e.id] then bad = key .. " " .. l[1] .. " : doublon " .. e.id end
          seen[e.id] = true
          if not ns.ClassCanWear(e.d, p.class, b.level or 60) then bad = key .. " " .. l[1] .. " : " .. e.id .. " pas pour la classe" end
          if not (e.d.fac == 0 or e.d.fac == ns:PlayerInfo().faction) then bad = key .. " : " .. e.id .. " de l'autre camp" end
          -- (carquois et munitions : le meilleur que ce niveau peut porter, même obtenu bien avant)
          if r.extra then if e.d.req > (b.level or 60) then bad = key .. " " .. l[1] .. " : " .. e.id .. " trop haut" end
          elseif b.level and (ns.LevelToGet(e.d) > b.level or ns.LevelToGet(e.d) < b.level - 9) then bad = key .. " " .. l[1] .. " : " .. e.id .. " hors des niveaux" end
        end
      end
    end
  end
end
check("toutes les spés (" .. specs .. ") × 7 listes : objets portables, du bon camp, sans doublon, 5 au plus", specs >= 30 and not bad, bad)
check("aucune liste vide hors PvP", not empty, empty)
local load = math.max(1, witness() / math.max(ref, 1e-6), ref / 0.02)
print(string.format("  (le plus long : %.0f ms, %s %s ; témoin %.0f ms, ralentissement ×%.1f)", slow * 1000, tostring(slowKey), tostring(slowList), ref * 1000, load))
-- (un seul calcul peut tomber sur un à-coup de la machine quand tous les tests tournent ensemble : on juge le
-- troisième plus long ; un vrai ralentissement touche toutes les spés)
table.sort(times, function(a, b) return a > b end)
local third = times[3] or slow
check("calcul le plus long sous 80 ms (à machine libre)", third < 0.08 * load, string.format("%.0f ms, ×%.1f", third * 1000, load))
-- Classement des guides : l'ordre de la liste, premier portable en tête
local b = ns.BisBoard("WARRIOR_FURY", "pre")
local want
for _, v in ipairs(ns.BIS_CONSENSUS.WARRIOR_FURY.head) do local d = ns.DBItem(v[1]); if d and ns.ClassCanWear(d, "WARRIOR", 60) and (d.fac == 0 or d.fac == ns:PlayerInfo().faction) then want = v[1] break end end
check("guides : la tête de la liste des guides en premier", b.from == "guides" and b.sources == 5 and b.rows[1].slot == "head" and b.rows[1].items[1].id == want, b.rows[1].items[1].id)
check("même tableau redemandé : gardé", ns.BisBoard("WARRIOR_FURY", "pre") == b)
check("liste inconnue : avant raid", ns.BisBoard("WARRIOR_FURY", "zzz").list == "pre" and ns.BisBoard("ZZZ", "pre") == nil)
-- Variante sans guide : le set simulé en tête, jamais de butin de raid avant raid
local sim
for key, p in pairs(ns.PROFILES) do if p.class and not ns.BIS_CONSENSUS[key] and ns.BIS_SETS[key] then sim = key break end end
if sim then
  local sb, raid, headOk = ns.BisBoard(sim, "pre"), nil, true
  for _, r in ipairs(sb.rows) do
    for i, e in ipairs(r.items) do
      if ns.IsRaidItem(e.d) then raid = e.id end
      if e.sim and i > 2 then headOk = false end
    end
  end
  check("variante sans guide (" .. sim .. ") : set simulé en tête, pas de butin de raid", sb.from == "sim" and not raid and headOk, raid)
end
-- Style d'armes
for key, p in pairs(ns.PROFILES) do
  if p.class and p.weapons == "2h" then
    local x, oh = ns.BisBoard(key, "l40"), false
    for _, r in ipairs(x.rows) do if r.slot == "oh" or r.slot == "1h" then oh = true end end
    check("spé à deux mains (" .. key .. ") : pas de main gauche ni d'arme à une main en montée", not oh)
    break
  end
end
-- (25/12/2026, « aucune arme ? ») les armes à deux mains ont leur ligne ; chaque spé a au moins une ligne d'arme
local noWeapon, fillBad
for key, p in pairs(ns.PROFILES) do
  if p.class then
    for _, l in ipairs({ "pre", "raid" }) do
      local x, weapon = ns.BisBoard(key, l), false
      for _, r in ipairs(x.rows) do
        if r.slot == "2h" or r.slot == "mh" then weapon = true end
        -- (29/12/2026, « oui, retire-les ») plus aucun objet ajouté d'après les stats dans un tableau des guides
        -- (seule exception : l'emplacement cité sans aucun objet encore en jeu, rempli en entier par les stats)
        local nFill = 0
        for _, e in ipairs(r.items) do if e.fill then nFill = nFill + 1 end end
        if nFill > 0 and nFill < #r.items then fillBad = key .. " " .. l .. " " .. r.slot end
      end
      if not weapon then noWeapon = key .. " " .. l end
    end
  end
end
check("chaque spé a une ligne d'arme (avant raid et raid)", not noWeapon, noWeapon)
local arms = ns.BisBoard("WARRIOR_ARMS", "pre")
local two
for _, r in ipairs(arms.rows) do if r.slot == "2h" then two = r end end
check("guerrier Armes : ligne « Deux mains », la tête des guides en premier", two and two.items[1].id == ns.BIS_CONSENSUS.WARRIOR_ARMS["2h"][1][1] and #two.items >= 2, two and #two.items)
check("tableau des guides : jamais un choix des guides complété d'après les stats", not fillBad, fillBad)
do
  local hb = ns.BisBoard("HUNTER_BM", "pre")
  local back
  for _, r in ipairs(hb.rows) do if r.slot == "back" then back = r end end
  local cited = 0
  for _, v in ipairs(ns.BIS_CONSENSUS.HUNTER_BM.back or {}) do cited = cited + 1 end
  check("chasseur, dos (capture : « Fourrure du hurleur · stats ») : rien que ce que citent les guides", back and #back.items <= cited and not hb.filled, back and #back.items)
end
local heads = ns.BisHeads(b)
local n = 0
for _, r in ipairs(b.rows) do n = n + math.min(#r.items, r.pair and 2 or 1) end
check("premiers choix : un par emplacement, deux pour les anneaux et les bijoux", #heads == n and n >= 15, #heads)
local places, total = ns.BisPlaces(b), 0
for _, pl in ipairs(places) do total = total + pl.n end
check("lieux : chaque premier choix compté une fois, le plus fourni d'abord", total == #heads and (not places[2] or places[1].n >= places[2].n), total)

-- 2. La page BiS est retirée (31/12/2026, « 3 endroits pour afficher les bis ? », choix « retirer les deux autres ») :
-- un seul endroit, l'onglet « Liste BiS » de la page Équipement ; le calcul reste, il classe cet onglet
check("plus de page BiS : ni dans les pages, ni au menu", ns._BisDoll == nil and ns.ShowBis == nil)
do
  local inMenu = false
  for _, sub in ipairs(ns._SUBJECTS and ns._SUBJECTS.perso or {}) do for _, pg in ipairs(sub[4] or {}) do if pg == "bis" then inMenu = true end end end
  for _, pg in ipairs(ns.PAGES or ns._PAGES or {}) do if pg[1] == "bis" then inMenu = true end end
  check("… absente de l'onglet Équipement", not inMenu)
  SlashCmdList.WFOPTIMIZER("bis"); RunTimers()
  check("/wfo bis : la page Équipement, onglet « Liste BiS »", WFOHubFrame.page == "gear" and WFOHubFrame.planTab == "bis", tostring(WFOHubFrame.page))
end
-- (26/12/2026, « faire la différence si c'est mieux d'avoir une arme à deux mains ou deux armes à une main »)
do
  local function rows(b) local t = {}; for _, r in ipairs(b.rows) do t[r.slot] = r end return t end
  local b = ns.BisBoard("HUNTER_BM", "pre")
  local r, h = rows(b), b.hands
  check("spé libre de ses armes : deux mains comparé à la paire", h ~= nil and h.two > 0 and h.pair > 0 and r["2h"].hand ~= nil and r.mh.hand ~= nil, h and h.best)
  check("… le verdict suit les notes, les lignes le portent", (h.best == "2h") == (h.two > h.pair and h.pct >= 2) and (r["2h"].hand == "best") == (h.best == "2h") and (r.mh.hand == "best") == (h.best == "pair"))
  local heads, lost = ns.BisHeads(b), false
  for _, e in ipairs(heads) do for _, row in ipairs(b.rows) do if row.hand == "less" and row.items[1] == e then lost = true end end end
  check("… seul le côté gagnant compte parmi les premiers choix", not lost)
  -- (chasseur : deux armes ; sans ligne de main gauche, la paire compte bien deux armes)
  if not r.oh then
    local one = ns:StatsScore(r.mh.items[1].d.stats, "HUNTER_BM", ns.PROFILES.HUNTER_BM.w, r.mh.items[1].d)
    check("… paire sans ligne de main gauche : deux armes comptées, la seconde à moitié de ses dégâts", h.pair > one * 1.2, h.pair .. " / " .. one)
  end
  local f = ns.BisBoard("WARRIOR_FURY", "pre")
  check("style d'armes imposé (deux armes) : pas de verdict, la ligne à deux mains reste « variante »", f.hands == nil)
  check("spé libre de ses armes (mage) : un verdict", ns.BisBoard("MAGE_FIRE", "pre").hands ~= nil)
end
-- Paladin « Horion sacré » : pas de guide, et un libram n'a pas de stats ; sa ligne « Distance » vient du set simulé
do
  local function row(b, slot) for _, r in ipairs(b.rows) do if r.slot == slot then return r end end end
  local set, relic = ns.BIS_SETS.PALADIN_SHOCK, nil
  for id in pairs(set) do local d = ns.DBItem(id); if d and d.loc == "INVTYPE_RELIC" then relic = id end end
  for _, l in ipairs({ "pre", "raid" }) do
    local r = row(ns.BisBoard("PALADIN_SHOCK", l), "ranged")
    check("Horion sacré, liste « " .. l .. " » : le libram de son set simulé en ligne « Distance »", relic ~= nil and r ~= nil and #r.items == 1 and r.items[1].id == relic and r.items[1].sim == true, r and r.items[1].id)
  end
  check("… pas dans une liste par niveau", row(ns.BisBoard("PALADIN_SHOCK", "l40"), "ranged") == nil)
  -- Toute spé dont le set simulé porte une relique a une ligne « Distance » avant raid
  local missing
  for key, st in pairs(ns.BIS_SETS) do
    local has
    for id in pairs(st) do local d = ns.DBItem(id); if d and d.loc == "INVTYPE_RELIC" then has = true end end
    if has and not row(ns.BisBoard(key, "pre"), "ranged") then missing = key end
  end
  check("aucune spé ne perd la relique de son set simulé", missing == nil, missing)
  local one = 0
  for _, r in ipairs(ns.BisBoard("PALADIN_HOLY", "pre").rows) do if r.slot == "ranged" then one = one + 1 end end
  check("spé avec guide : une seule ligne « Distance », celle des guides", one == 1, one)
end
-- Chasseur : carquois et munitions (28/12/2026, « on peut aussi inclure le carquois dans les bis et personne n'en parle
-- jamais (cela change la vitesse d'attaque) »)
do
  local function row(b, slot) for _, r in ipairs(b.rows) do if r.slot == slot then return r end end end
  local b = ns.BisBoard("HUNTER_MM", "pre")
  local q, a = row(b, "quiver"), row(b, "ammo")
  check("chasseur : une ligne « Carquois » et une ligne « Munitions », en fin de tableau", q and a and b.rows[#b.rows] == a and b.rows[#b.rows - 1] == q and q.label == "Carquois" and a.label == "Munitions")
  check("le carquois de 15 % et 18 cases en tête", q.items[1].id == 18714 and q.items[1].note():find("15", 1, true) and q.items[1].note():find("18", 1, true), q.items[1].id)
  check("carquois et giberne au même bonus et aux mêmes cases : à égalité", q.items[2].rank == q.items[3].rank and q.items[2].id == 19319 and q.items[3].id == 19320 and q.items[1].rank == 1 and q.items[2].rank == 2)
  check("cinq au plus par ligne", #q.items == 5 and #a.items == 5)
  check("munitions : les plus de dégâts d'abord, flèche et balle à égalité", a.items[1].id == 274387 and a.items[2].id == 274388 and a.items[1].rank == a.items[2].rank and a.items[3].score < a.items[1].score
    and a.items[1].note():find("24.6", 1, true) ~= nil, a.items[1].note())
  local heads = ns.BisHeads(b)
  local inHeads = false
  for _, e in ipairs(heads) do if e.id == 18714 or e.id == 274387 then inHeads = true end end
  check("… hors des premiers choix : ni « déjà à toi », ni « où aller »", not inHeads and pcall(ns.BisPlaces, b))
  local l20 = ns.BisBoard("HUNTER_BM", "l20")
  local q20, a20 = row(l20, "quiver"), row(l20, "ammo")
  local ok20 = q20 ~= nil and a20 ~= nil
  for _, e in ipairs(ok20 and q20.items or {}) do ok20 = ok20 and e.d.req <= 20 end
  for _, e in ipairs(ok20 and a20.items or {}) do ok20 = ok20 and e.d.req <= 20 end
  check("liste « Niveau 20 » : seulement ce qu'on porte à ce niveau, le meilleur d'abord", ok20 and a20.items[1].id ~= 274387 and q20.items[1].id ~= 18714, a20 and a20.items[1].id)
  for _, l in ipairs({ "raid", "pvp" }) do check("aussi dans la liste « " .. l .. " »", row(ns.BisBoard("HUNTER_SV", l), "quiver") ~= nil) end
  local none = true
  for _, k in ipairs({ "WARRIOR_FURY", "ROGUE_COMBAT", "MAGE_FIRE", "DRUID_FERAL", "PALADIN_RET" }) do none = none and row(ns.BisBoard(k, "pre"), "quiver") == nil and row(ns.BisBoard(k, "pre"), "ammo") == nil end
  check("les autres classes n'ont pas ces lignes", none)
end
print(fails == 0 and "BIS : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
