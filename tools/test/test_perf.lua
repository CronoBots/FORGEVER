-- Optimisations (3.9.3) : événements limités au joueur, équipement recalculé seulement s'il change, historique de
-- l'hôtel des ventes borné, envoi au site sous la limite du serveur, sauvegarde allégée, classement gardé par spé,
-- libellés du menu qui ne passent plus sous la pastille
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(c, m) print((c and "OK     " or "ÉCHEC  ") .. m); if not c then fails = fails + 1 end end

-- 1. Événements d'unité : seulement le joueur
local mainUnits, manaUnits
for f in pairs(EVENT_FRAMES) do
  local u = rawget(f, "_units")
  if u and u.UNIT_INVENTORY_CHANGED then mainUnits = u.UNIT_INVENTORY_CHANGED end
  if u and u.UNIT_POWER_UPDATE then manaUnits = u.UNIT_POWER_UPDATE end
end
check(mainUnits and mainUnits[1] == "player", "équipement : événement limité au joueur")
check(manaUnits and manaUnits[1] == "player", "mana : événement limité au joueur")

-- 2. UNIT_INVENTORY_CHANGED sans pièce portée changée (objet ramassé, pile coupée) : rien n'est recalculé
FireEvent("UNIT_INVENTORY_CHANGED", "player"); RunTimers() -- première signature
local g0 = ns.gen
FireEvent("UNIT_INVENTORY_CHANGED", "player"); RunTimers()
check(ns.gen == g0, "objet ramassé (équipement inchangé) : pas de recalcul")
local oldLink = GetInventoryItemLink
GetInventoryItemLink = function(u, slot)
  if slot == 1 then return "|cff1eff00|Hitem:10552:1503::::::::60:::::|h[Test]|h|r" end
  return oldLink(u, slot)
end
FireEvent("UNIT_INVENTORY_CHANGED", "player"); RunTimers()
check(ns.gen > g0, "pièce portée changée (enchantement) : recalcul")
GetInventoryItemLink = oldLink
local g1 = ns.gen
FireEvent("PLAYER_EQUIPMENT_CHANGED", 1); RunTimers()
check(ns.gen > g1, "PLAYER_EQUIPMENT_CHANGED : toujours pris en compte")

-- 3. Historique de l'hôtel des ventes : un objet plus en vente perd ses jours de plus de 14 jours
local day = math.floor(time() / 86400)
local data = { prices = { [100] = { p = 500, n = 1 } }, hist = {
  [100] = (day - 20) .. ":400," .. (day - 3) .. ":450",
  [200] = (day - 30) .. ":100," .. (day - 15) .. ":120", -- plus en vente, tout est vieux : retiré
  [300] = (day - 40) .. ":100," .. (day - 2) .. ":90",  -- plus en vente, un jour récent : gardé, le vieux retiré
} }
ns._AHHistoryWork(data)(math.huge)
check(data.hist[200] == nil, "historique : objet disparu depuis plus de 14 jours retiré")
check(data.hist[300] == (day - 2) .. ":90", "historique : objet disparu récemment gardé, vieux jours retirés")
check(data.hist[100]:find((day - 3) .. ":450", 1, true) and not data.hist[100]:find((day - 20) .. ":", 1, true)
  and data.hist[100]:find(day .. ":500", 1, true), "historique : objet en vente mis à jour (14 jours)")

-- 5. Sauvegarde allégée à la connexion
local now = time()
ns.db.errLog = { old = { n = 1, t = now - 40 * 86400 }, recent = { n = 2, t = now - 86400, _sentSession = true } }
local realVersion = ns.WFOVersion
ns.WFOVersion = function() return "3.9.3" end -- (la simulation ne lit pas le .toc)
ns.db.errSent = { a = "0.0.1", b = "3.9.3" }
local gd = ns:GuildDB()
if gd then
  gd.events.vieux = { id = "vieux", date = now - 40 * 86400 }
  gd.events.futur = { id = "futur", date = now + 86400 }
end
ns:PruneSavedData()
check(ns.db.errLog.old == nil and ns.db.errLog.recent and ns.db.errLog.recent._sentSession == nil,
  "erreurs : vieilles retirées, marque de session effacée")
check(ns.db.errSent.a == nil and ns.db.errSent.b == "3.9.3", "rapports d'une ancienne version retirés, version actuelle gardée")
ns.WFOVersion = function() return "?" end
ns.db.errSent = { a = "0.0.1" }
ns:PruneSavedData()
check(ns.db.errSent.a == "0.0.1", "version inconnue : rien n'est retiré")
ns.WFOVersion = realVersion
if gd then check(gd.events.vieux == nil and gd.events.futur ~= nil, "sorties passées depuis plus de 30 jours retirées, à venir gardées") end

-- 6. Classement par emplacement : gardé pour chaque spé (l'infobulle « toutes les spés » ne recalcule plus tout)
local link = GetInventoryItemLink("player", 1) or "wfo:10552"
local keys = ns:ClassProfileKeys()
if #keys >= 2 then
  pcall(ns.SlotRank, ns, link, keys[1]); pcall(ns.SlotRank, ns, link, keys[2])
  local all = ns._slotRanks
  check(all and all.byKey[keys[1] .. "|pre"] and all.byKey[keys[2] .. "|pre"], "classement gardé pour deux spés à la fois")
end

-- 7. Menu : des noms trop longs (traduction, police plus large) sont coupés, les entrées restent entre le bord et la roue
local function entry(tw)
  local e = { label = { GetStringWidth = function() return tw end, SetWidth = function(self, w) self.w = w end } }
  function e:ClearAllPoints() end
  function e:SetPoint(_, x) self.x = x end
  function e:SetWidth(w) self.w = w end
  return e
end
for _, tw in ipairs({ 50, 200 }) do
  for _, n in ipairs({ 11, 14 }) do
    local row = {}
    for i = 1, n do row[i] = { b = entry(tw) } end
    ns._FitTopNav({ row = row, gear = false })
    local last, inside = row[n].b, true
    for _, o in ipairs(row) do if o.b.label.w > o.b.w then inside = false end end
    check(last.x + last.w <= 1200 - 2 - 14 - 54 and inside, "menu : " .. n .. " noms de " .. tw .. " px dans la barre (" .. (last.x + last.w) .. ")")
  end
end

if fails > 0 then os.exit(1) end
print("OPTIMISATIONS OK")
