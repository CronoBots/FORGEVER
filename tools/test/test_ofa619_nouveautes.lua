-- Relecture de OneForAll 6.19 (20/12/2026), lot « nouveautés » : Gear Score (formule de TacoTip, éteint au départ),
-- niveau d'objet dans l'infobulle, page « Zone actuelle » des familiers, bénéfice dans le détail d'une recette, liste
-- BiS de l'infobulle au choix (avant raid, raid, les deux)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Gear Score : épique de niveau 66 en tête (sous le niveau 100 : table à part) = floor((66 - 0.25) / 1.6275 × 1.8618) = 75
local LV, Q, LOC = {}, {}, {}
local oldL, oldLoc, oldInfo = ns.GetItemLevel, ns.GetEquipLoc, ns.ItemInfo
ns.GetItemLevel = function(l) return LV[l] or oldL(l) end
ns.GetEquipLoc = function(l) return LOC[l] or oldLoc(l) end
C_Item.GetItemQualityByID = function(l) return Q[l] end
ns.ItemInfo = function(l) if LV[l] then return {} end return oldInfo(l) end
local function item(name, lv, q, loc) LV[name], Q[name], LOC[name] = lv, q, loc; return name end
local head = item("tete", 66, 4, "INVTYPE_HEAD")
check("épique de niveau 66 en tête : 75", ns.GearScoreItem(head) == 75, ns.GearScoreItem(head))
local blue = item("bleu", 60, 3, "INVTYPE_SHOULDER")
-- floor((60 - 0.75) / 1.8 × 0.75 × 1.8618) = 45
check("bleu de niveau 60 aux épaules : 45", ns.GearScoreItem(blue) == 45, ns.GearScoreItem(blue))
local ep = item("epique_bas", 90, 4, "INVTYPE_CHEST")
-- (épique sous le niveau 100 : table à part) floor((90 - 0.25) / 1.6275 × 1.8618) = 102
check("épique sous le niveau 100 : sa table", ns.GearScoreItem(ep) == 102, ns.GearScoreItem(ep))
check("chemise : ne compte pas", ns.GearScoreItem(item("chemise", 60, 2, "INVTYPE_BODY")) == 0)
local bow = item("arc", 66, 4, "INVTYPE_RANGED")
local axe = item("hache", 66, 4, "INVTYPE_2HWEAPON")
local bowS, axeS = ns.GearScoreItem(bow), ns.GearScoreItem(axe)
local hunter = ns.GearScoreOf({ [1] = head, [16] = axe, [18] = bow }, "HUNTER")
check("chasseur : arc × 5,3224, mêlée × 0,3164", hunter == math.floor(75 + axeS * 0.3164 + bowS * 5.3224), hunter)
local war = ns.GearScoreOf({ [1] = head, [16] = axe, [18] = bow }, "WARRIOR")
check("guerrier : chaque pièce à son poids", war == 75 + axeS + bowS, war)
LOC.inconnue = "INVTYPE_HEAD"
check("pièce pas encore connue : pas de score", ns.GearScoreOf({ [1] = "inconnue" }, "WARRIOR") == nil)
check("couleur par palier", ns.GearScoreText(2000):find("a335ee", 1, true) ~= nil)
check("éteint au départ", not ns.GearScoreOn())

-- Niveau d'objet dans l'infobulle : seulement quand le réglage est mis, et pour une pièce d'équipement
local tip = { lines = {} }
function tip:AddDoubleLine(a, b) self.lines[#self.lines + 1] = tostring(a) .. "=" .. tostring(b) end
local fn = ns.TOOLTIP_EXTRA[#ns.TOOLTIP_EXTRA]
for _, f in ipairs(ns.TOOLTIP_EXTRA) do local t2 = { lines = {} }; t2.AddDoubleLine = tip.AddDoubleLine end
local function lines(link)
  tip.lines = {}
  for _, f in ipairs(ns.TOOLTIP_EXTRA) do pcall(f, tip, 1, link, function() end) end
  for _, l in ipairs(tip.lines) do if l:find("^Niveau d'objet=") then return l end end
end
check("niveau d'objet : rien sans le réglage", lines(head) == nil)
ns:SetConfort("tipItemLevel", true)
check("niveau d'objet : 66", lines(head) == "Niveau d'objet=66", lines(head))
check("niveau d'objet : pas pour une chemise", lines("chemise") == nil)
ns:SetConfort("tipItemLevel", false)
ns.GetItemLevel, ns.GetEquipLoc, ns.ItemInfo = oldL, oldLoc, oldInfo

-- Liste BiS de l'infobulle : avant raid ou raid (palier 1)
local raidItem
for _, groups in pairs(ns.BIS_RAID) do for _, list in pairs(groups) do
  local d = not raidItem and list[1] and ns.DBItem(list[1][1])
  if d and d.fac == 0 and d.src ~= "p" then raidItem = list[1][1] end -- (pas un objet réservé à un camp)
end end
local r1 = ns:BisSpecs(raidItem, "raid")
check("liste de raid : l'objet y est classé", r1 ~= nil and #r1 > 0, raidItem)
check("réglage : avant raid au départ", (ns:Confort("bisTipList") or "pre") == "pre")
local l = ns._BisLines(raidItem, false, "raid")
check("titre « BiS · Raid »", l and tostring(l[1][1]):find("BiS · Raid", 1, true) ~= nil)

-- Familiers : zone actuelle, les bêtes d'ici qui t'apprennent un rang qui te manque
local abi, beast, rank
for _, a in ipairs(ns.PET_ABILITIES or {}) do
  if a[3] == "w" then
    for i, r in ipairs(a.r) do
      for _, b in ipairs(r.f or {}) do
        if not abi and b[3] > 0 and tonumber(tostring(b[2]):match("^(%d+)") or 99) <= 60 then abi, beast, rank = a, b, i end
      end
    end
  end
end
C_Map.GetBestMapForUnit = function() return beast[3] end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
ns.PetSpellKnown = function() return false end
ns._PetsView.view = "near"; WFOHubFrame = WFOHubFrame or {}
ns:ShowHub("pets")
local hub = WFOHubFrame
local hit, other = false, false
for _, d in ipairs(hub.list or {}) do
  if d.beast then
    if d.beast.id == beast[1] then hit = true end
    local ok = false
    for _, p in ipairs(d.beast.places) do if p.map == beast[3] or p.zone then ok = true end end
    if not ok then other = true end
  end
end
check("zone actuelle : la bête d'ici qui enseigne", hit, beast[7])
check("zone actuelle : seulement les bêtes d'ici", not other)
ns.PetSpellKnown = function() return true end
ns:ShowHub("pets")
local any = false
for _, d in ipairs(hub.list or {}) do if d.line and d.line:find("apprendre", 1, true) then any = true end end
check("tout connu : plus rien à apprendre", not any)
ns._PetsView.view = "fam"

if fails > 0 then error(fails .. " échec(s)") end
print("TOUT EST BON")
