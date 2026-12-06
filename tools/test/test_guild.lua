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
print(ns:GuildExport():sub(1, 200))
-- Export WFOG2 : en-tête, 19 champs par personnage, recettes et équipement présents, sortie avec son identifiant
do
  local ex = ns:GuildExport()
  assert(ex:match("^WFOG2|"), "ÉCHEC en-tête WFOG2")
  for line in ex:gmatch("[^\n]+") do
    if not line:match("^WFOG") and not line:match("^E;") then
      local n = select(2, line:gsub(";", "")) + 1
      if n ~= 19 then print("ÉCHEC export : " .. n .. " champs") end
      local f = {}
      for x in (line .. ";"):gmatch("(.-);") do f[#f + 1] = x end
      if f[1] == "Drakotan-Hurlesang" and not f[17]:match("~i15") then print("ÉCHEC export : recettes absentes") end
      if f[14] == "" then print("ÉCHEC export : équipement absent") end
    elseif line:match("^E;") then
      local n = select(2, line:gsub(";", "")) + 1
      if n ~= 7 then print("ÉCHEC export sortie : " .. n .. " champs") end
    end
  end
  print("export WFOG2 vérifié")
end
-- Synchronisation : exports rangés dans la sauvegarde à la déconnexion
do
  FireEvent("PLAYER_LOGOUT")
  local db = WFO_DB
  local n = 0
  for name, code in pairs(db.syncChars or {}) do n = n + 1; if not code:match("^WFO2|") or code:find('"') then print("ÉCHEC sync perso " .. name) end end
  if n == 0 then print("ÉCHEC sync : aucun personnage") end
  if not (db.syncGuild and db.syncGuild:match("^WFOG2|") and not db.syncGuild:find("\n") and db.syncGuild:find("%^%^")) then print("ÉCHEC sync guilde") end
  print("sync vérifiée : " .. n .. " perso, guilde " .. #(db.syncGuild or "") .. " caractères")
end
-- Objets vus en jeu (client français) : nom et niveau requis rangés pour le synchroniseur
do
  function GetLocale() return "frFR" end
  local real = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(id) if id == 13404 then return "Masque de l'Ombre", nil, 3, 60, 58 end return real(id) end
  ns:NoteItem("|cffffffff|Hitem:13404::::|h[x]|h|r")
  local n = 0
  for id, v in pairs(WFO_DB.syncItems or {}) do n = n + 1; if not v:match("^[^~]+~%d+~%d+$") then print("ÉCHEC syncItems " .. id .. " " .. v) end end
  if n == 0 then print("ÉCHEC syncItems vide") end
  print("syncItems : " .. n)
end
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
-- Collecte en arrière-plan des noms de toute la base
do
  function GetLocale() return "frFR" end
  local real = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(id) return "Objet " .. id, nil, 3, 60, 58 end
  -- Hors instance ; les objets en mémoire sont lus sans requête, les autres à 2 requêtes par seconde
  local realInst = IsInInstance
  IsInInstance = function() return false end
  local asked = {}
  local loaded = {}
  C_Item.IsItemDataCachedByID = function(id) return id % 10 ~= 0 or loaded[id] == true end
  C_Item.RequestLoadItemDataByID = function(id) asked[#asked + 1] = id; loaded[id] = true end
  WFO_DB.syncScanV = nil
  ns:StartItemNameScan()
  local before = #asked
  RunTimers()
  for _ = 1, 3000 do RunTimers() end
  print("requêtes au serveur : " .. #asked .. " (au plus 2 par seconde)")
  IsInInstance = realInst
  local n = 0
  for _ in pairs(WFO_DB.syncItems) do n = n + 1 end
  if n < ns.ITEMS_COUNT then print("ÉCHEC collecte : " .. n .. " / " .. ns.ITEMS_COUNT) end
  if WFO_DB.syncScanV ~= 1 then print("ÉCHEC collecte non terminée") end
  print("collecte : " .. n)
  C_Item.GetItemInfo = real
end
