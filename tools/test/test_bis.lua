-- Module BiS (24/12/2026) : le meilleur équipement de chaque classe et de chaque spé, en tableau par emplacement.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local hub

-- 1. Le calcul : toutes les spés, toutes les listes
check("module chargé, page allumée", ns.BisBoard ~= nil and ns.PageOn("bis") == true)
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
check("aucune liste vide hors JcJ", not empty, empty)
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
check("guerrier Armes : ligne « Deux mains », la tête des guides en premier", two and two.items[1].id == ns.BIS_CONSENSUS.WARRIOR_ARMS["2h"][1][1] and #two.items >= 3, two and #two.items)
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

-- 2. La page
ns:ShowHub("bis"); RunTimers()
hub = WFOHubFrame
local S = ns._BisView
check("s'ouvre sur ta classe et ta spé, liste d'avant raid au niveau 60", hub.page == "bis" and S.class == "HUNTER" and S.key == ns:GetProfileKey() and S.list == "pre", tostring(S.key) .. " " .. tostring(S.list))
check("titre : classe · spé", clean(hub.pageTitle._text):find("Chasseur", 1, true) ~= nil and clean(hub.pageTitle._text):find(" · ", 1, true) ~= nil, hub.pageTitle._text)
check("sous-titre : d'où vient le classement", clean(hub.pageSub._text):find("5 guides", 1, true) ~= nil, hub.pageSub._text)
-- Colonne de gauche
local lines = ns._BisNavLines()
local classes, kids, firstClass = 0, 0, nil
for _, l in ipairs(lines) do if l.child then kids = kids + 1 else classes = classes + 1; firstClass = firstClass or l.key end end
check("à gauche : 9 classes, la tienne d'abord, ses spés dessous", classes == 9 and firstClass == "HUNTER" and kids == #ns.BisProfiles("HUNTER") and kids >= 3, classes .. " / " .. kids)
check("boutons de gauche créés, spés en retrait", hub.navButtons["bis:HUNTER"] ~= nil and hub.navButtons["bis:" .. S.key] ~= nil and hub.navButtons["bis:" .. S.key].child == true and not hub.navButtons["bis:HUNTER"].child)
check("onglet BiS en haut, à lui seul", (function() for _, t in ipairs(hub.tabRow) do if t.subject[1] == "bis" and #t.subject[4] == 1 then return true end end end)() == true)
-- Clic sur une autre classe : sa spé par défaut
for _, l in ipairs(lines) do if l.key == "WARRIOR" then l.click() end end
RunTimers()
check("clic sur Guerrier : sa spé par défaut, ses spés à gauche", S.class == "WARRIOR" and S.key == ns.CLASSES.WARRIOR.default and hub.navButtons["bis:WARRIOR_ARMS"] ~= nil and hub.navButtons["bis:WARRIOR_ARMS"]._shown, S.key)
for _, l in ipairs(ns._BisNavLines()) do if l.key == "WARRIOR_ARMS" then l.click() end end
RunTimers()
check("clic sur Armes", S.key == "WARRIOR_ARMS" and clean(hub.pageTitle._text):find("Armes", 1, true) ~= nil, hub.pageTitle._text)
-- Les cases
local function cells()
  local out = {}
  for _, r in ipairs(hub.rows) do
    local c = r._shown and rawget(r, "cardF")
    local x = c and rawget(c, "bisP")
    if x and r.data and r.data.row then for _, cb in ipairs(x.cells) do if cb._shown and cb.data then out[#out + 1] = cb end end end
  end
  return out
end
local cs = cells()
local board = ns.BisBoard("WARRIOR_ARMS", "pre")
-- (27/12/2026, « les bis anneaux et bijoux doivent toujours aller par deux ») la paire reliée : un trait et un « + »
do
  local pairs2, others, label = 0, 0, nil
  for _, r in ipairs(hub.rows) do
    local c = r._shown and rawget(r, "cardF")
    local x = c and rawget(c, "bisP")
    if x and r.data and r.data.row then
      local row = r.data.row
      if row.pair and row.items[2] then
        if x.paired and x.pairF._shown then pairs2 = pairs2 + 1 end
        label = c.sub._text
      elseif x.paired or x.pairF._shown then others = others + 1 end
    end
  end
  local want = 0
  for _, row in ipairs(board.rows) do if row.pair and row.items[2] then want = want + 1 end end
  check("anneaux et bijoux : les deux premières cases reliées, « par deux »", want >= 1 and pairs2 == want and label == "par deux", pairs2 .. " / " .. want .. " " .. tostring(label))
  check("les autres emplacements : pas de paire", others == 0, others)
  local n = 0
  for _, e in ipairs(ns.BisHeads(board)) do for _, row in ipairs(board.rows) do if row.pair and (row.items[1] == e or row.items[2] == e) then n = n + 1 end end end
  check("premiers choix : les deux pièces de chaque paire comptent", n == 2 * want, n)
end
check("tableau dessiné : au moins trois choix sur la première ligne", #cs >= 3 and cs[1].data.id == board.rows[1].items[1].id, #cs)
check("case : nom et provenance", cs[1].name._text ~= "" and clean(cs[1].sub._text) ~= "", cs[1].sub._text)
check("autre classe : pas de coche « à toi »", (function() for _, cb in ipairs(cs) do if cb.have._shown then return false end end return true end)())
check("fiche de droite : le premier objet du tableau", hub.selKey == "i" .. board.rows[1].items[1].id, hub.selKey)
-- Clic sur une case : sa fiche
local target = cs[2]
target._scripts.OnClick(target, "LeftButton"); RunTimers()
check("clic sur une case : objet choisi, gardé au redessin", hub.selKey == "i" .. target.data.id and S.sel == target.data.id, hub.selKey)
ns:ShowHub("bis"); RunTimers()
check("page redessinée : toujours le même objet", hub.selKey == "i" .. S.sel and hub.selData and hub.selData.id == S.sel)
-- Clic droit : liste de souhaits
cs = cells()
local id = cs[3].data.id
local before = ns:HubWishlist()[id]
cs[3]._scripts.OnClick(cs[3], "RightButton"); RunTimers()
check("clic droit : dans la liste de souhaits", (ns:HubWishlist()[id] and true or false) ~= (before and true or false))
ns:ToggleWish(id, ns:PlanForKey())
-- Le choix de la liste
local function pick(label)
  for _, tb in pairs(hub.toolButtons) do if tb._shown and PickChoice and tb.choices then for _, c in ipairs(tb.choices) do if c[2] == label then PickChoice(tb, label) return true end end end end
end
S.list = "raid"; ns:ShowHub("bis"); RunTimers()
check("liste « Avec le raid »", ns.BisBoard(S.key, "raid").list == "raid" and S.list == "raid")
S.list = "l30"; ns:ShowHub("bis"); RunTimers()
check("liste « Niveau 30 » : sous-titre des niveaux", clean(hub.pageSub._text):find("21", 1, true) ~= nil and clean(hub.pageSub._text):find("30", 1, true) ~= nil, hub.pageSub._text)
-- Ta spé : le bouton des souhaits et les coches
ns._BisHome(); S.list = "pre"; ns:ShowHub("bis"); RunTimers()
local btn
for _, tb in pairs(hub.toolButtons) do if tb._shown and tostring(tb.text and tb.text._text or tb._text):find("souhaits", 1, true) then btn = tb end end
local mineBoard = ns.BisBoard(S.key, "pre")
local todo = 0
for _, e in ipairs(ns.BisHeads(mineBoard)) do if not ns.BisOwned(e.id) and not e.soon and not ns:HubWishlist()[e.id] then todo = todo + 1 end end
check("ta spé : bouton « Premiers choix en souhaits »", (btn ~= nil) == (todo > 0), todo)
if btn then
  btn._scripts.OnClick(btn, "LeftButton"); RunTimers()
  local left = 0
  for _, e in ipairs(ns.BisHeads(mineBoard)) do if not ns.BisOwned(e.id) and not e.soon and not ns:HubWishlist()[e.id] then left = left + 1 end end
  check("clic : tous les premiers choix manquants en souhaits", left == 0, left)
end
-- Recherche
local name = ns.KeptItemName(mineBoard.rows[3].items[1].id)
hub.query = name; ns:ShowHub("bis"); RunTimers()
local shown = 0
for _, d in ipairs(hub.list) do if d.row then shown = shown + 1 end end
check("recherche d'un nom : seulement ses emplacements", shown >= 1 and shown < #mineBoard.rows, shown)
hub.query = "zzqqxx"; ns:ShowHub("bis"); RunTimers()
check("recherche sans résultat : dit", clean(hub.free._text):find("Aucun objet", 1, true) ~= nil, hub.free._text)
hub.query = nil
-- Niveau 34 : la liste de départ est celle du niveau
ns._BisView.list = nil
local lvl = UnitLevel
UnitLevel = function() return 34 end
ns:ShowHub("bis"); RunTimers()
check("personnage de niveau 34 : s'ouvre sur « Niveau 40 »", ns._BisView.list == "l40", ns._BisView.list)
UnitLevel = lvl
-- (audit du 24/12/2026) liste « Niveau 40 » : les mailles d'un chasseur sous le niveau 40 sont dites « au niveau 40 »
do
  local b40 = ns.BisBoard("HUNTER_BM", "l40")
  local late, wrong = 0, nil
  for _, r in ipairs(b40.rows) do
    for _, e in ipairs(r.items) do
      local mail = e.d.cls == 4 and e.d.sub == 3
      if e.late then late = late + 1 end
      if (mail and (e.d.req or 0) < 40) ~= (e.late == true) and mail then wrong = e.id end
    end
  end
  check("chasseur, niveau 40 : les mailles portées seulement à 40 sont marquées", late > 0 and wrong == nil, tostring(late) .. " " .. tostring(wrong))
  local none = true
  for _, r in ipairs(ns.BisBoard("MAGE_FIRE", "l40").rows) do for _, e in ipairs(r.items) do if e.late then none = false end end end
  check("mage : rien de marqué", none)
  -- Main gauche d'une spé à deux armes : l'arme des guides, pas un reste
  local fury = ns.BisBoard("WARRIOR_FURY", "pre")
  local oh, mh
  for _, r in ipairs(fury.rows) do if r.slot == "oh" then oh = r elseif r.slot == "mh" then mh = r end end
  check("Fureur : main gauche = Rafaleuse (871), premier choix de 4 guides sur 5", oh and oh.items[1].id == 871 and oh.items[1].first == 4 and oh.items[1].of == 5, oh and oh.items[1].id)
  check("Fureur : main droite toujours là, sans Rafaleuse en 2e", mh and mh.items[1].id == 22384 and mh.items[2].id ~= 871)
  -- Variante sans guide : les deux armes du set simulé, chacune en tête de sa ligne
  local v = ns.BisBoard("ROGUE_COMBAT_VENOM", "pre")
  local voh, vmh
  for _, r in ipairs(v.rows) do if r.slot == "oh" then voh = r elseif r.slot == "mh" then vmh = r end end
  local hands = ns.BIS_SET_HANDS.ROGUE_COMBAT_VENOM
  check("variante : main droite et main gauche du set simulé en tête de leur ligne", vmh and voh and vmh.items[1].id == hands[1] and voh.items[1].id == hands[2] and voh.items[1].sim == true)
  -- JcJ : aucune ligne ne disparaît (emplacements cités dont les objets ne sont pas encore en jeu : remplis par les stats JcJ)
  local ARM = { "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger", "trinket" }
  local missing = {}
  for key, p in pairs(ns.PROFILES) do
    if p.class and ns.BIS_PVP[key] then
      local has = {}
      for _, r in ipairs(ns.BisBoard(key, "pvp").rows) do has[r.slot] = #r.items end
      for _, sl in ipairs(ARM) do if not has[sl] then missing[#missing + 1] = key .. ":" .. sl end end
      if not (has.mh or has["2h"] or has.ranged) then missing[#missing + 1] = key .. ":arme" end
      if (p.dps == "melee") and not (has.mh or has["2h"]) then missing[#missing + 1] = key .. ":mêlée" end
    end
  end
  table.sort(missing)
  check("JcJ : les 12 emplacements et une arme pour chaque spé", #missing == 0, table.concat(missing, " "))
  -- Liste de raid d'une variante : dite « set simulé », pas « un guide »
  local sv = ns.BisBoard("HUNTER_SV", "raid")
  check("raid d'une variante : vient du set simulé", sv.from == "sim" and sv.rows[1].items[1].sim == true, sv.from)
end
-- Commande
ns._BisView.list = "pre"; ns:ShowHub("home"); RunTimers()
SlashCmdList.WFOPTIMIZER("bis"); RunTimers()
check("/wfo bis ouvre la page", hub.page == "bis")
-- En anglais
local lang = ns.LANG
ns.LANG = "en"
ns:ShowHub("bis"); RunTimers()
check("anglais : sous-titre traduit", clean(hub.pageSub._text):find("guides", 1, true) ~= nil and not clean(hub.pageSub._text):find("classement", 1, true), hub.pageSub._text)
-- (audit du 24/12/2026) les noms d'emplacement du tableau suivent la langue
do
  -- (le test change de langue en cours de route : les phrases anglaises ne sont pas chargées, on vérifie le passage par ns.Tr ;
  -- tools/i18n/en.json a bien chaque emplacement)
  local keepTr = ns.Tr
  ns.Tr = function(t) if t == "Tête" then return "Head" end return keepTr(t) end
  ns:ShowHub("bis"); RunTimers()
  ns.Tr = keepTr
  local label
  for _, r in ipairs(hub.rows) do
    local c = r._shown and rawget(r, "cardF")
    if c and r.data and r.data.row and not label then label = clean(c.name._text) end
  end
  check("anglais : première ligne « Head », pas « Tête »", label == "Head", label)
  local help = {}
  local keep = ns.Print
  ns.Print = function(t) help[#help + 1] = tostring(t) end
  SlashCmdList.WFOPTIMIZER("aide")
  ns.Print = keep
  local all = table.concat(help, "\n")
  check("aide anglaise : /wfo bis ouvre l'onglet, /wfo find cherche", all:find("/wfo bis|r: open the BiS tab", 1, true) ~= nil and all:find("/wfo find|r: best items", 1, true) ~= nil)
end
ns.LANG = lang
-- Menu : des noms de spés qui tiennent et qui se distinguent (24/12/2026 : deux « Démonologie (Marq… »)
do
  local function ulen(x) return select(2, x:gsub("[^\128-\191]", "")) end
  local bad, twice = {}, {}
  for class in pairs(ns.CLASSES) do
    local seen = {}
    for k, name in pairs(ns._BisNavNames(class)) do
      if seen[name] then twice[#twice + 1] = name end
      seen[name] = true
      local full = select(2, ns.BisNames(k))
      if name ~= full and ulen(name) > 22 and ulen(full) > 22 and not full:find(name:sub(2), 1, true) then bad[#bad + 1] = name end
    end
  end
  check("menu : aucun nom en double dans une classe", #twice == 0, table.concat(twice, ", "))
  check("menu : noms abrégés tirés du nom entier", #bad == 0, table.concat(bad, ", "))
  local w = ns._BisNavNames("WARLOCK")
  local list = {}; for _, v in pairs(w) do list[#list + 1] = v end; table.sort(list)
  check("démoniste : les deux Démonologie se lisent", table.concat(list, "|"):find("Démonologie (ombre)", 1, true) and table.concat(list, "|"):find("Démonologie (feu)", 1, true), table.concat(list, "|"))
  local h = ns._BisNavNames("HUNTER"); local hl = {}; for _, v in pairs(h) do hl[#hl + 1] = v end; table.sort(hl)
  check("chasseur : Survie garde son nom", table.concat(hl, "|"):find("Survie (alternance)", 1, true) ~= nil, table.concat(hl, "|"))
  -- Un seul guide : pas de « 1 guides »
  local one
  for key in pairs(ns.BIS_RAID) do local b = ns.BisBoard(key, "raid"); if b and b.from == "guides" and (b.sources or 1) == 1 then one = key break end end
  if one then
    ns.ShowBis(one, "raid"); RunTimers()
    check("un seul guide : phrase au singulier", not clean(hub.pageSub._text):find("1 guides", 1, true) and clean(hub.pageSub._text):find("un guide", 1, true) ~= nil, hub.pageSub._text)
  else check("un seul guide : une spé à tester", false) end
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
  local m = ns.BisBoard("MAGE_FIRE", "pre")
  S.class, S.key, S.list = "MAGE", "MAGE_FIRE", "pre"; ns:ShowHub("bis")
  check("la phrase de la page dit le verdict", m.hands ~= nil and clean(hub.pageSub._text):find("Armes :", 1, true) ~= nil, hub.pageSub._text)
end

print(fails == 0 and "BIS : TOUT OK" or (fails .. " échec(s)"))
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
  -- La page les dessine sans erreur, avec leur bonus à la place de la provenance
  local V = ns._BisView
  V.class, V.key, V.list = "HUNTER", "HUNTER_MM", "pre"
  hub.query = nil
  local okPage, err = pcall(function() ns:ShowHub("bis"); RunTimers() end)
  check("la page du chasseur se dessine sans erreur", okPage, err)
  local subQ, nameQ, labelQ, subA
  for _, r in ipairs(hub.rows) do
    local c = r._shown and rawget(r, "cardF")
    local x = c and rawget(c, "bisP")
    local rw = x and r.data and r.data.row
    if rw and rw.slot == "quiver" then subQ, nameQ, labelQ = clean(x.cells[1].sub._text), clean(x.cells[1].name._text), clean(c.sub._text) end
    if rw and rw.slot == "ammo" then subA = clean(x.cells[1].sub._text) end
  end
  check("case du carquois : son nom, et son bonus à la place de la provenance", nameQ and nameQ ~= "" and subQ and subQ:find("15 %", 1, true) and subQ:find("18 cases", 1, true), tostring(nameQ) .. " / " .. tostring(subQ))
  check("… sous le titre de la ligne : « selon ton arme »", labelQ == "selon ton arme", labelQ)
  check("case des munitions : ses dégâts par seconde", subA and subA:find("24.6", 1, true) ~= nil, subA)
  -- (28/12/2026, « le duo d'anneaux, de bijoux, tous les deux dans la colonne BIS vu qu'il y a 2 emplacements ») la paire
  -- l'une sous l'autre dans la colonne du 1er choix, sa ligne plus haute ; le 3e objet passe en 2e colonne
  -- (28/12/2026, « le bis n'est pas censé être une seule sorte d'équipement ? ») une seule sorte d'armes montrée
  local hb = ns.BisBoard("HUNTER_MM", "pre")
  local pairOk, tall, plain, shownSlots = false, nil, nil, {}
  for _, r in ipairs(hub.rows) do
    local c = r._shown and rawget(r, "cardF")
    local x = c and rawget(c, "bisP")
    local rw = x and r.data and r.data.row
    if rw then
      shownSlots[rw.slot] = true
      if rw.slot == "finger" and rw.items[3] then
        local c1, c2, c3 = x.cells[1], x.cells[2], x.cells[3]
        pairOk = c1.col == 1 and c2.col == 1 and c3.col == 2 and c1.data.id == rw.items[1].id and c2.data.id == rw.items[2].id and c3.data.id == rw.items[3].id
          and c1._shown and c2._shown and x.pairF._shown and not x.plus._shown
        tall = r.data.cellH
      elseif rw.slot == "head" then plain = r.data.cellH end
    end
  end
  check("anneaux : les deux pièces dans la colonne du 1er choix, la troisième en 2e colonne", pairOk)
  check("… sa ligne est plus haute que les autres", tall and plain and tall > plain * 1.5, tostring(tall) .. " / " .. tostring(plain))
  -- (28/12/2026, « optimise le style de la présentation des BiS et BiS 2, BiS 3 · autre style ») le meilleur choix se
  -- détache : bande teintée, trait de couleur, icône plus grande ; les suivants plus petits ; titres des colonnes
  do
    local sizes, headX, headRow, pairBar, plainBar, band = {}, nil, nil, nil, nil, true
    local setSize = MockFrame.SetSize
    for _, r in ipairs(hub.rows) do
      local c = r._shown and rawget(r, "cardF")
      local x = c and rawget(c, "bisP")
      if x and r.data and r.data.key == "bis:cols" then headX = x end
      local rw = x and r.data and r.data.row
      if rw then
        band = band and x.best._shown and not x.under._shown
        if rw.slot == "finger" then pairBar = x.bestBar._shown elseif rw.slot == "head" then plainBar = x.bestBar._shown; headRow = x end
      end
    end
    check("chaque ligne : la bande du meilleur choix", band == true)
    check("… son trait de couleur, sauf sur une paire (elle a déjà le sien)", plainBar == true and pairBar == false)
    check("titres : « MEILLEUR CHOIX », puis « 2E CHOIX », un filet sous le premier", headX and headX.heads[1]._text == "MEILLEUR CHOIX" and headX.heads[2]._text == "2E CHOIX"
      and headX.under._shown and not headX.best._shown, headX and headX.heads[1]._text)
    check("titre de ligne plus large : « Deux mains » tient", ns._BisLabelW == 116)
  end
  local less, kept = 0, 0
  for _, rw in ipairs(hb.rows) do
    if ns._BisHiddenRow(rw) then less = less + 1; if shownSlots[rw.slot] then kept = kept + 1 end end
  end
  check("armes : la sorte la moins bonne n'a plus de ligne, la phrase du haut dit l'écart", (hb.hands == nil or hb.hands.best == "tie" or less >= 1) and kept == 0
    and (hb.hands == nil or clean(hub.pageSub._text):find("Armes :", 1, true) ~= nil), less .. " / " .. kept)
  -- Un clic sur la case : la fiche de droite s'ouvre sans erreur
  hub.selKey = "i18714"
  check("clic sur le carquois : sa fiche sans erreur", pcall(function() ns:ShowHub("bis"); RunTimers() end) and V.sel == 18714, V.sel)
end
if fails > 0 then error(fails .. " échec(s)") end
