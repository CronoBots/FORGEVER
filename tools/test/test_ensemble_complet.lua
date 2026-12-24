-- Ensemble complet (24/12/2026, EnsembleComplet.lua) : les pièces qui vont le mieux ensemble, toucher au plafond,
-- bonus d'ensemble comptés, un objet pris une seule fois, armes selon le style de la spé.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
ns.Notice = function() end
local function bump() ns._slotRanks = nil; ns.valGen = ns.valGen + 1 end

local r = ns:BestFullSet()
check("un ensemble pour la spé active", type(r) == "table" and #r.rows >= 14 and r.key == ns:GetProfileKey(), r and #r.rows)
check("jamais moins bien que ton équipement", r.total >= r.worn - 1e-6 and r.gain >= -1e-6, r.total .. " / " .. r.worn)
check("le même appel rend le même résultat (cache)", ns:BestFullSet() == r)
bump()
local r2 = ns:BestFullSet()
local same = #r2.rows == #r.rows
for i, x in ipairs(r.rows) do if not r2.rows[i] or r2.rows[i].id ~= x.id or r2.rows[i].slot ~= x.slot then same = false end end
check("recalculé : exactement les mêmes pièces", same and math.abs(r2.total - r.total) < 1e-6)
-- Un objet une seule fois, chaque emplacement une seule fois, dans l'ordre de la fenêtre
local ids, slots, dup, order, last = {}, {}, nil, true, 0
local pos = {}
for i, sg in ipairs(ns.FULLSET_SLOTS) do pos[sg[1]] = i end
for _, x in ipairs(r.rows) do
  if ids[x.id] or slots[x.slot] then dup = x.id end
  ids[x.id], slots[x.slot] = true, true
  if pos[x.slot] <= last then order = false end
  last = pos[x.slot]
end
check("aucun objet ni emplacement en double, ordre de la fenêtre", not dup and order, dup)
-- Armes : deux mains seule, ou main droite et main gauche
local mh, oh
for _, x in ipairs(r.rows) do if x.slot == 16 then mh = x elseif x.slot == 17 then oh = x end end
local two = mh and ns.TWOH_LOCS[ns.GetEquipLoc(mh.link) or ""]
check("arme à deux mains : pas de main gauche", mh ~= nil and not (two and oh), mh and mh.id)
-- Toucher : jamais gaspillé quand un autre choix existait (le total compte l'excès comme perdu)
if r.hit then check("toucher : valeurs cohérentes", r.hit.cap > 0 and r.hit.gear >= 0 and r.hit.over == math.max(0, r.hit.gear - math.max(0, r.hit.cap - r.hit.base)), r.hit.gear) end

-- Meilleur que « le mieux noté de chaque emplacement » dès que le toucher dépasse : plafond abaissé à 2 %
local prof = ns.PROFILES[r.key]
if prof.hit then
  local old = ns.db.caps[prof.hit]
  ns.db.caps[prof.hit] = 2; bump()
  local low = ns:BestFullSet()
  check("plafond de toucher bas : moins de toucher choisi", low.hit.gear < r.hit.gear, low.hit.gear .. " / " .. r.hit.gear)
  check("plafond bas : presque rien au-delà", low.hit.over <= 10, low.hit.over)
  ns.db.caps[prof.hit] = old; bump()
end

-- Aucun échange d'une seule pièce ne fait mieux (contrôle indépendant, sur les notes de l'addon)
local function totalOf(rows)
  local s, hit, sets, seen = 0, 0, {}, {}
  for _, x in ipairs(rows) do
    s = s + ns:ScoreItem(x.link, { slot = x.slot, profileKey = r.key, intrinsic = true }); hit = hit + ns:HitOf(x.link)
    local sid = ns.ITEM_SET and ns.ITEM_SET[x.id]
    if sid and not seen[x.id] then seen[x.id] = true; sets[sid] = (sets[sid] or 0) + 1 end
  end
  if r.hit then
    local room = math.max(0, r.hit.cap - r.hit.base)
    if hit > room then s = s - (hit - room) * ns:GetWeights(r.key).HIT / r.hit.rpp end
  end
  for sid, n in pairs(sets) do s = s + ns:SetBonusValue(sid, n, r.key) end
  return s
end
check("le total annoncé est bien celui des pièces", math.abs(totalOf(r.rows) - r.total) < 1e-6, totalOf(r.rows) .. " / " .. r.total)
local idx, better = ns:WearableIndex(), nil
local groups = {}
for _, g in ipairs(ns.ITEM_GROUPS) do groups[g.key] = g end
for i, x in ipairs(r.rows) do
  if x.slot ~= 16 and x.slot ~= 17 then
    for loc in pairs(groups[x.group].locs) do
      for _, d in ipairs(idx.byLoc[loc] or {}) do
        if not ids[d.id] and ns:InGearMode(d, r.key) then
          local keep = r.rows[i]
          r.rows[i] = { slot = x.slot, group = x.group, id = d.id, link = "wfo:" .. d.id }
          local t = totalOf(r.rows)
          r.rows[i] = keep
          if t > r.total + 0.01 then better = d.id .. " (" .. x.group .. ") +" .. (t - r.total) end
        end
      end
    end
  end
end
check("aucune autre pièce du jeu, seule, ne fait mieux", not better, better)

-- Objet écarté : il sort de l'ensemble ; emplacement verrouillé : ta pièce reste
local first
for _, x in ipairs(r.rows) do if not x.worn and x.slot ~= 16 and x.slot ~= 17 then first = x break end end
if first then
  ns:SetBlocked(first.id, true)
  local b = ns:BestFullSet()
  local still = false
  for _, x in ipairs(b.rows) do if x.id == first.id then still = true end end
  check("objet écarté : plus dans l'ensemble, total un peu plus bas", not still and b.total <= r.total + 1e-6)
  ns:SetBlocked(first.id, false)
  local wornLink = ns:Equipped().links[first.slot]
  if wornLink then
    ns:ToggleLock(first.slot); bump()
    local l = ns:BestFullSet()
    local got
    for _, x in ipairs(l.rows) do if x.slot == first.slot then got = x end end
    check("emplacement verrouillé : ta pièce, marquée portée et verrouillée", got and got.id == ns.GetItemID(wornLink) and got.worn and got.locked, got and got.id)
    ns:ToggleLock(first.slot); bump()
  end
end

-- Styles d'armes des autres spés, et vitesse
for _, k in ipairs({ "WARRIOR_FURY", "WARRIOR_ARMS", "WARRIOR_PROT", "MAGE_FROST", "PRIEST_HOLY" }) do
  local q = ns:BestFullSet(k)
  local m, o
  for _, x in ipairs(q.rows) do if x.slot == 16 then m = x elseif x.slot == 17 then o = x end end
  local style = ns.PROFILES[k].weapons
  local mt = m and ns.TWOH_LOCS[ns.GetEquipLoc(m.link) or ""] and true or false
  local ol = o and ns.GetEquipLoc(o.link)
  local okStyle = (style ~= "2h" or (mt and not o)) and (style ~= "shield" or (not mt and (not o or ol == "INVTYPE_SHIELD"))) and (style ~= "dw" or not mt or not ns:CanDW())
  check(k .. " : armes selon le style (" .. tostring(style) .. ")", m ~= nil and okStyle and not (mt and o), tostring(m and m.id) .. " / " .. tostring(o and o.id))
end
bump()
collectgarbage("collect"); collectgarbage("stop")
local c = os.clock(); ns:BestFullSet(); local ms = (os.clock() - c) * 1000
collectgarbage("restart")
print(string.format("        premier calcul : %.0f ms", ms))
check("premier calcul en moins de 60 ms", ms < 60, ms)

-- La page
ns:ShowHub("fullset"); RunTimers()
local hub = WFOHubFrame
local full = ns:BestFullSet()
check("page : la bonne page, son titre", hub.page == "fullset" and hub.pageTitle:GetText() == "Ensemble complet", hub.page)
local n, wornRows, okRows = 0, 0, true
for i, d in ipairs(hub.list) do
  if d.id then
    n = n + 1
    local x = full.rows[n]
    if not x or x.id ~= d.id or not d.right or d.right == "" then okRows = false end
    if d.sub == "Déjà sur toi" then wornRows = wornRows + 1 end
  end
end
local wornWant = 0
for _, x in ipairs(full.rows) do if x.worn then wornWant = wornWant + 1 end end
check("page : une ligne par pièce, dans l'ordre, avec son emplacement", n == #full.rows and okRows, n)
check("page : « Déjà sur toi » pour les pièces portées", wornRows == wornWant, wornRows .. " / " .. wornWant)
local sub = hub.pageSub:GetText() or ""
check("page : le résumé dit les pièces à changer et le toucher", sub:find("à changer", 1, true) ~= nil and (not full.hit or sub:find("toucher", 1, true) ~= nil), sub)
-- « Tout ajouter aux souhaits »
local btn
for i = 1, 4 do local b = hub.toolButtons[i]; if b and b:IsShown() and b.text:GetText() == "Tout ajouter aux souhaits" then btn = b end end
check("page : le bouton « Tout ajouter aux souhaits »", btn ~= nil)
if btn then
  local w = ns:Wishlist()
  local before = 0; for _ in pairs(w) do before = before + 1 end
  btn._scripts.OnClick(btn, "LeftButton"); RunTimers()
  local miss = 0
  for _, x in ipairs(full.rows) do if not x.worn and not w[x.id] then miss = miss + 1 end end
  local wornIn = false
  for _, x in ipairs(full.rows) do if x.worn and w[x.id] then wornIn = true end end
  check("un clic : toutes les pièces manquantes en souhaits, pas celles portées", miss == 0 and not wornIn, miss)
end
-- Minimums de stats : l'ensemble les respecte d'abord, la page dit où on en est
do
  bump()
  local free = ns:BestFullSet()
  check("sans minimum : rien d'annoncé", free.mins == nil and ns:GearMins() == nil)
  local function gearSum(rows, k)
    local s = 0
    for _, x in ipairs(rows) do
      if k:sub(1, 3) == "RES" then s = s + (tonumber((ns.ITEM_RESIST[x.id] or ""):match(k .. "=(%d+)")) or 0)
      else s = s + ((ns:GetItemStatTable(x.link) or {})[k] or 0) end
    end
    return s
  end
  local fire0, sta0 = gearSum(free.rows, "RESFIRE"), gearSum(free.rows, "STA")
  ns:SetGearMin("RESFIRE", fire0 + 60)
  local f = ns:BestFullSet()
  local m = f.mins and f.mins[1]
  check("résistance au feu demandée : atteinte", m and m.k == "RESFIRE" and m.ok and m.got >= fire0 + 60 and m.got == gearSum(f.rows, "RESFIRE"), m and m.got)
  check("… au prix d'un peu de note, jamais plus", f.total <= free.total + 1e-6 and f.total > free.total * 0.5, f.total .. " / " .. free.total)
  check("gardé pour ce personnage et cette spé seulement", ns.db.gearMin[ns.charKey][f.key].RESFIRE == fire0 + 60 and ns:GearMins("MAGE_FROST") == nil)
  ns:SetGearMin("STA", sta0 + 40)
  local g = ns:BestFullSet()
  check("deux minimums : les deux atteints, dans l'ordre de la liste (endurance d'abord)", #g.mins == 2 and g.mins[1].k == "STA" and g.mins[1].ok and g.mins[2].ok, g.mins[1].got .. " / " .. g.mins[2].got)
  -- Impossible : dit « non atteint », avec le mieux possible, sans erreur
  ns:SetGearMin("RESFIRE", 9999)
  local imp = ns:BestFullSet()
  local mf
  for _, x in ipairs(imp.mins) do if x.k == "RESFIRE" then mf = x end end
  check("minimum impossible : non atteint, mais le plus de résistance possible", mf and not mf.ok and mf.got > fire0 + 60 and mf.need == 9999, mf and mf.got)
  -- La page : bouton, résumé coloré, saisie
  ns:SetGearMin("RESFIRE", fire0 + 60); ns:ShowHub("fullset"); RunTimers()
  local bm
  for i = 1, 4 do local b2 = hub.toolButtons[i]; if b2 and b2:IsShown() and tostring(b2.text:GetText()):find("Minimums (2)", 1, true) then bm = b2 end end
  check("page : bouton « Minimums (2) »", bm ~= nil)
  local sub2 = hub.pageSub:GetText() or ""
  check("page : le résumé donne chaque minimum, en vert s'il est atteint", sub2:find("|cff40e060Résistance au feu", 1, true) ~= nil and sub2:find("|cff40e060Endurance", 1, true) ~= nil, sub2)
  local asked
  local realAsk = ns.Ask
  ns.Ask = function(o) asked = o end
  PickChoice(bm, "Endurance")
  check("un choix : la question, avec la valeur actuelle", asked and asked.edit == tostring(sta0 + 40) and asked.text:find("Endurance", 1, true) ~= nil, asked and asked.edit)
  asked.onAccept("0"); RunTimers()
  check("0 : ce minimum part", ns:GearMins().STA == nil and ns:GearMins().RESFIRE ~= nil)
  asked.onAccept("abc 120 "); RunTimers()
  check("saisie avec autre chose que des chiffres : le nombre seul", ns:GearMins().STA == 120, ns:GearMins().STA)
  for i = 1, 4 do local b2 = hub.toolButtons[i]; if b2 and b2:IsShown() and tostring(b2.text:GetText()):find("Minimums", 1, true) then bm = b2 end end
  PickChoice(bm, "Aucun minimum"); RunTimers()
  check("« Aucun minimum » : tout part, rien ne reste en mémoire", ns:GearMins() == nil and ns.db.gearMin[ns.charKey] == nil)
  ns.Ask = realAsk
  ns:SetGearMin("PASUNESTAT", 5); ns:SetGearMin("STA", -3)
  check("stat inconnue ou valeur négative : rien", ns:GearMins() == nil)
  local back = ns:BestFullSet()
  check("minimums retirés : le même ensemble qu'au départ", math.abs(back.total - free.total) < 1e-6 and back.mins == nil)
end
-- Le choix « Voir » la propose, et la page se coupe dans les réglages
check("page allumée d'office, et coupable", ns.PageOn("fullset") == true)
ns:SetConfort("page:fullset", false); check("coupée dans les réglages", ns.PageOn("fullset") == false); ns:SetConfort("page:fullset", true)
print(fails == 0 and "ENSEMBLE COMPLET : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
