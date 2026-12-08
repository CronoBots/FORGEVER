dofile("tools/test/test_drakotan.lua")
local function clean(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
FireEvent("PLAYER_LOGIN"); RunTimers()
-- Recettes (ancienne API)
function GetTradeSkillLine() return "Travail du cuir", 300, 300 end
function GetNumTradeSkills() return 120 end
function GetTradeSkillInfo(i) return "R" .. i, i == 1 and "header" or "optimal" end
function GetTradeSkillItemLink(i) return "|cffffffff|Hitem:" .. (15000 + i) .. "::::|h[x]|h|r" end
SENT = {}
ns:ScanRecipes(); RunTimers(); RunTimers()
local maxLen, n = 0, #SENT
for _, m in ipairs(SENT) do maxLen = math.max(maxLen, #m[2]) end
print("messages envoyés :", n, "taille max :", maxLen, "canal :", SENT[1] and SENT[1][3])
print("membres locaux :", (function() local c = 0 for _ in pairs(ns:GuildDB().members) do c = c + 1 end return c end)())
-- Création d'une sortie (Drakotan est officier, rang 1)
ns:GuildCreateEvent("MC samedi 21h Sur Discord"); RunTimers()
local id, e = next(ns:GuildDB().events)
print("sortie :", e.raid, os.date("%A %d/%m %H:%M", e.date), "note=[" .. e.note .. "]")
local out = {}
for _, m in ipairs(SENT) do out[#out + 1] = m[2] end
-- Rejoue les messages comme s'ils venaient de Drakotan, vus par Thrallia
local realName = UnitName
UnitName = function(u) if u == "player" then return "Thrallia" end return realName(u) end
ns.db.guild = nil
for _, m in ipairs(out) do ns:OnGuildMessage("WFOG", m, "GUILD", "Drakotan-Hurlesang") end
RunTimers()
local d = ns:GuildDB()
local m = d.members["Drakotan-Hurlesang"]
print("reçu Drakotan :", m and m.class, m and m.level, m and m.spec, m and m.role, m and m.ilvl, "accès mc/ubrs/bwl :", m and m.att.mc, m and m.att.ubrs, m and m.att.bwl)
print("recettes reçues :", m and m.recipes["Travail du cuir"] and select(2, m.recipes["Travail du cuir"]:gsub(",", ",")) + 1)
print("sortie reçue :", (function() local _, e2 = next(d.events) return e2 and (e2.raid .. " par " .. e2.by) end)())
-- Faux : un non-officier essaie de créer une sortie, Thrallia (rang 3) usurpe une fiche
ns:OnGuildMessage("WFOG", "1~E~abc^ZG^" .. (os.time() + 9999) .. "^Sansaddon-Hurlesang^^" .. os.time() .. "^0", "GUILD", "Sansaddon-Hurlesang")
print("sortie d'un non-officier acceptée ?", d.events.abc ~= nil)
ns:OnGuildMessage("WFOG", "1~P~Drakotan-Hurlesang^MAGE^Orc^1^x^D^1^1^^000000000^^^" .. (os.time() + 99) .. "^^", "GUILD", "Sansaddon-Hurlesang")
print("usurpation refusée ?", d.members["Drakotan-Hurlesang"].class == "HUNTER")
-- Thrallia s'inscrit, dispo, recherche
ns:UpdateMyRecord()
ns:GuildSignup(id, "Y")
ns:ToggleAvail(17); ns:ToggleAvail(18); RunTimers()
for _, t in ipairs({ "members", "avail", "events", "crafts", "att", "me" }) do
  WFOHubFrame = WFOHubFrame
  ns:ShowHub("guild"); WFOHubFrame.gtab = t; ns:ShowHub("guild")
  local rows = {}
  for _, r in ipairs(WFOHubFrame.rows) do if r._shown then rows[#rows + 1] = clean(r.name._text) .. " | " .. clean(r.sub._text) .. " | " .. clean(r.right._text) end end
  print("== " .. t .. " (" .. #rows .. ")" .. (WFOHubFrame.free._text ~= "" and (" " .. clean(WFOHubFrame.free._text)) or ""))
  for i = 1, math.min(4, #rows) do print("   " .. rows[i]) end
end
WFOHubFrame.gquery = "15003"; ns:ShowHub("guild")
print("disponibilité grille sam soirée :", clean(WFOHubFrame.grid and WFOHubFrame.grid.cells[17].text._text or "?"))
-- Marchand : coût (or et monnaies) et grade requis
do
  function GetLocale() return "frFR" end
  function GetMerchantNumItems() return 1 end
  function GetMerchantItemLink() return "|cffa335ee|Hitem:272452::::|h[Lame]|h|r" end
  function GetMerchantItemInfo() return "Lame", 0, 0 end
  function GetMerchantItemCostInfo() return 2 end
  function GetMerchantItemCostItem(i, j) if j == 1 then return 0, 15000, nil, "Points d'honneur" end return 0, 3, "|cff|Hitem:20558::::|h[Marque d'honneur du goulet des Chanteguerres]|h|r", nil end
  local real = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(id) if id == 272452 then return "Lame", nil, 4, 65, 60, "Arme", "Épée", 1, "INVTYPE_WEAPON" end return real(id) end
  C_TooltipInfo = C_TooltipInfo or {}
  C_TooltipInfo.GetMerchantItem = function() return { lines = { { leftText = "Lame" }, { leftText = "Rang requis : Sergent-chef" } } } end
  ns:ScanMerchant()
  local v = WFO_DB.syncVendor and WFO_DB.syncVendor[272452]
  if v ~= "0~15000:Points d'honneur/3:Marque d'honneur du goulet des Chanteguerres~Rang requis : Sergent-chef" then print("ÉCHEC marchand " .. tostring(v)) end
  print("marchand : " .. tostring(v))
end
