-- Fiche d'un donjon : la molette sur le butin d'un boss. Chaque objet se voit une fois et une seule du haut en bas,
-- l'ordre ne bouge pas d'un cran à l'autre (objets de même valeur compris), et un cran ne refait pas toute la page.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local CURSOR = 0
function GetCursorPosition() return CURSOR, 0 end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:ShowHub("instances")
local hub = WFOHubFrame
local ZID = 9020172 -- Stratholme, côté mort-vivant : un boss à 22 objets
hub.instSel, hub.instTab, hub.instBoss, hub.bossOff, hub.lootOff = ZID, "boss", false, 0, 0
ns:ShowHub("instances"); RunTimers()
local v = hub.instView
v.GetEffectiveScale = function() return 1 end
local boss
for _, g in ipairs(ns:InstanceContent(ZID)) do if g.kind == "boss" and (not boss or #g.items > #boss.items) then boss = g end end
hub.instBoss = boss.npc; ns:ShowHub("instances"); RunTimers()

local function seen() local t = {}; for _, c in ipairs(v.loot) do if c:IsShown() then t[#t + 1] = c.data.id end end return t end
local function wheel(x, d) CURSOR = x; v._scripts.OnMouseWheel(v, d) end
local page = #seen()
check("le boss a plus d'objets que de places (" .. #boss.items .. " / " .. page .. ")", #boss.items > page and page >= 4)

-- Descente cran par cran : l'ordre complet se reconstitue, sans doublon ni oubli
local order, pos, bad = {}, {}, {}
for i, id in ipairs(seen()) do order[i] = id; pos[id] = i end
local crans = 0
for _ = 1, 40 do
  local before = hub.lootOff
  wheel(500, -1)
  if hub.lootOff == before then break end
  crans = crans + 1
  for i, id in ipairs(seen()) do
    local at = hub.lootOff * 2 + i
    if order[at] and order[at] ~= id then bad[#bad + 1] = at .. " : " .. id .. " au lieu de " .. order[at] end
    if pos[id] and pos[id] ~= at then bad[#bad + 1] = id .. " vu en " .. pos[id] .. " et en " .. at end
    order[at] = id; pos[id] = at
  end
end
local n = 0; for _ in pairs(pos) do n = n + 1 end
check("descente : chaque objet à sa place, sans doublon" .. (bad[1] and (" (" .. bad[1] .. ")") or ""), #bad == 0)
check("descente : les " .. #boss.items .. " objets vus une fois (" .. n .. ")", n == #boss.items and #order == #boss.items)
check("le bas est atteint et la molette s'y arrête", crans > 0 and crans == math.ceil((#boss.items - page) / 2))

-- Remontée : même ordre
local back = {}
for _ = 1, 40 do
  for i, id in ipairs(seen()) do if order[hub.lootOff * 2 + i] ~= id then back[#back + 1] = id end end
  if hub.lootOff == 0 then break end
  wheel(500, 1)
end
check("remontée : même ordre, jusqu'au premier", #back == 0 and hub.lootOff == 0)

-- Un cran ne refait pas la page (titre, boutons, calculs), et rien ne bouge une fois au bout
local pages, show = 0, ns.ShowHub
ns.ShowHub = function(...) pages = pages + 1; return show(...) end
wheel(500, -1); wheel(500, 1)
check("molette : seulement la fiche redessinée", pages == 0)
local drawn = 0
local fill = v.loot[1].name.SetText
v.loot[1].name.SetText = function(...) drawn = drawn + 1; return fill(...) end
wheel(500, 1)
check("tout en haut : un cran de plus ne redessine rien", drawn == 0 and hub.lootOff == 0)
v.loot[1].name.SetText = nil
ns.ShowHub = show

-- La page redessinée plusieurs fois (portraits reçus, sacs qui changent) : même ordre
local ref = table.concat(seen(), ",")
local same = true
for _ = 1, 6 do ns:ShowHub("instances"); RunTimers(); if table.concat(seen(), ",") ~= ref then same = false end end
check("page redessinée : l'ordre du butin ne change pas", same)
local function names() local t = {}; for _, r in ipairs(v.bossRows) do if r:IsShown() then t[#t + 1] = r.npc end end return table.concat(t, ",") end
local b0 = names()
for _ = 1, 4 do ns.gen = (ns.gen or 0) + 1; ns:ShowHub("instances"); RunTimers() end
check("boss : même ordre après un nouveau calcul", names() == b0)

-- Souris sur la liste des boss : elle défile si elle dépasse, sinon c'est le butin qui défile
hub.instSel, hub.instBoss, hub.bossOff, hub.lootOff = 1584, false, 0, 0 -- Profondeurs de Rochenoire : 29 boss
ns:ShowHub("instances"); RunTimers()
wheel(50, -1)
check("souris sur les boss : la liste des boss défile, pas le butin", hub.bossOff == 1 and hub.lootOff == 0)
hub.instSel, hub.instBoss, hub.bossOff, hub.lootOff = 9025573, false, 0, 0 -- Hache-tripes Nord : 6 boss, 24 objets au premier
ns:ShowHub("instances"); RunTimers()
wheel(50, -1)
check("liste des boss entière à l'écran : la molette fait défiler le butin", hub.bossOff == 0 and hub.lootOff == 1)

-- L'infobulle suit l'objet arrivé sous la souris
local c = v.loot[1]
c.IsMouseOver = function() return true end
local tips, tip = {}, GameTooltip.SetHyperlink
GameTooltip.SetHyperlink = function(_, l) tips[#tips + 1] = l end
wheel(500, -1)
check("infobulle : celle de l'objet maintenant sous la souris", tips[#tips] == "item:" .. c.data.id)
GameTooltip.SetHyperlink = tip; c.IsMouseOver = nil

-- « Tout le butin » : même ordre à chaque dessin
hub.instTab = "loot"; ns:ShowHub("instances"); RunTimers()
local function list() local t = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then t[#t + 1] = tostring(r.data.id) end end return table.concat(t, ",") end
local l0, ok = list(), true
for _ = 1, 4 do ns:ShowHub("instances"); RunTimers(); if list() ~= l0 then ok = false end end
check("tout le butin : même ordre à chaque dessin", ok and #l0 > 20)

-- Quêtes et cartes : elles passent par la même molette
hub.instTab, hub.bossOff, hub.lootOff = "quests", 0, 0; hub.instSel = 1584; ns:ShowHub("instances"); RunTimers()
wheel(50, -1)
check("quêtes : la molette fait défiler la liste", hub.bossOff == 1)
hub.instSel, hub.instFilter, hub.instOff = false, "all", 0; ns:ShowHub("instances"); RunTimers()
wheel(50, -1)
check("cartes des donjons : la molette les fait défiler", hub.instOff == 1)
for _ = 1, 60 do wheel(50, -1) end
local off = hub.instOff
wheel(50, 1)
check("cartes : au bout, remonter répond au premier cran", hub.instOff == off - 1)

print(fails == 0 and "=== TOUT PASSE ===" or ("=== " .. fails .. " ÉCHEC(S) ==="))
if fails > 0 then os.exit(1) end
