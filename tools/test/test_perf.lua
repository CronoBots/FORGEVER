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
ns._AHRecordHistory(data)
check(data.hist[200] == nil, "historique : objet disparu depuis plus de 14 jours retiré")
check(data.hist[300] == (day - 2) .. ":90", "historique : objet disparu récemment gardé, vieux jours retirés")
check(data.hist[100]:find((day - 3) .. ":450", 1, true) and not data.hist[100]:find((day - 20) .. ":", 1, true)
  and data.hist[100]:find(day .. ":500", 1, true), "historique : objet en vente mis à jour (14 jours)")

-- 4. Envoi des prix au site : jamais au-delà de 850 000 caractères (le serveur refuse au-delà de 900 000)
local k = next(ns.db.ah or {}) or "Hurlesang-Horde"
ns.db.ah = ns.db.ah or {}
local big = { t = time(), prices = {}, hist = {} }
local h = {}
for d = day - 13, day do h[#h + 1] = d .. ":123456789" end
local hs = table.concat(h, ",")
for id = 1, 5900 do big.prices[100000 + id] = { p = 123456, n = 99 }; big.hist[100000 + id] = hs end
ns.db.ah["Test-" .. (PLAYER.faction or "Horde")] = big
local s = ns:SyncAHString()
check(s and #s <= 850000 and s:find("^WFOA1|"), "envoi HV : " .. (s and #s or 0) .. " caractères (≤ 850 000)")
ns.db.ah["Test-" .. (PLAYER.faction or "Horde")] = nil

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
  check(all and all.byKey[keys[1]] and all.byKey[keys[2]], "classement gardé pour deux spés à la fois")
end

-- 7. Menu : libellé jamais sous la pastille (coupé avec « … » s'il est trop long)
local lbl = { SetWidth = function(self, w) self.w = w end, SetWordWrap = function(self, v) self.wrap = v end }
local btn = { label = lbl, icon = { GetWidth = function() return 18 end }, GetWidth = function() return 230 end }
ns.FitNavLabel(btn, 0); local wFree = lbl.w
ns.FitNavLabel(btn, 22)
check(wFree and lbl.w and lbl.w == wFree - 28 and lbl.wrap == false, "menu : la place de la pastille est retirée du libellé")

if fails > 0 then os.exit(1) end
print("OPTIMISATIONS OK")
