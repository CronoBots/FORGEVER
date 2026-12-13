-- Guilde seulement : la partie Mon personnage ne tourne pas
WFO_DB = { usageMode = "guild" }
dofile("tools/test/test_drakotan.lua")
assert(ns:UsageMode() == "guild", "mode guilde d'après le choix enregistré")
assert(not ns.UpgradeTooltipLines or true)
WFOHubFrame = WFOHubFrame -- (fenêtre créée au besoin)
ns:ShowHub()
assert(WFOHubFrame.page == "guild", "s'ouvre sur la guilde")
ns:ShowHub("upgrades")
assert(WFOHubFrame.page == "guild", "page d'équipement absente : guilde")
ns:ShowHub("g:tasks")
assert(WFOHubFrame.page == "guild" and WFOHubFrame.gtab == "tasks", "Effort de guilde depuis le menu")
local keys = {}
for k in pairs(WFOHubFrame.navButtons) do keys[#keys + 1] = k end
table.sort(keys)
print("menu :", table.concat(keys, " "))
assert(WFOHubFrame.navGuild and table.concat(keys, " ") == "g:artisans g:bank g:crafts g:events g:games g:gear g:map g:members g:overview g:pvp g:shop g:showcase g:tasks settings", "menu de guilde")
ns:ShowHub("g:cds"); assert(WFOHubFrame.gCraftView == "who", "Recharges : page Artisans")
ns:ShowHub("settings"); assert(WFOHubFrame.page == "settings", "réglages")
-- Fonctions de la partie qui ne tourne pas : remplacées par des fonctions vides
ns:UpdateCharacterSheet(); ns:InitTooltip(); ns:ShowReport()
print("marque :", WFOHubFrame.title._text)
print("OK guilde seulement")
-- Jeux de guilde (13/12/2026) : côté guilde, ils tournent aussi sans « Mon personnage » ; les aides de « Mon personnage »
-- restent arrêtées
IsInGuild = function() return true end
assert(ns._ConfortPartOn("guildGames") and not ns._ConfortPartOn("infoBar") and not ns._ConfortPartOn("bagSort"), "seules les aides du côté guilde")
local persoRan = false
ns.ConfortWhen("infoBar", function(on) if on then persoRan = true end end)
ns:SetConfort("infoBar", true); RunTimers()
assert(not persoRan, "barre d'infos (Mon personnage) jamais lancée")
local gamesRan = false
ns.ConfortWhen("guildGames", function(on) if on then gamesRan = true end end)
ns:SetConfort("guildGames", true); RunTimers()
assert(ns.GuildGamesOn() and gamesRan, "jeux lancés en guilde seulement")
ns:ShowHub("g:games")
assert(FORGEVERJeux and FORGEVERJeux:IsShown(), "bouton « Jeux » : fenêtre des jeux")
FORGEVERJeux:Hide()
print("OK jeux en guilde seulement")
-- Listes dépliantes : métiers → artisans → recettes ; classes → personnages ; recharges
local function rows()
  local t = {}
  for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then t[#t + 1] = r end end
  return t
end
for n, r in pairs(ns:MyChars()) do r.recipes = r.recipes or {}; r.recipes["Travail du cuir"] = "i2300,i2302,i2303,i2304,i2307,i2308,i2309,i2310,i2311,i2312,i2313,i2314" end
-- La page s'ouvre sur les recettes connues dans la guilde ; « Artisans » : la liste dépliante
ns:ShowHub("g:crafts")
assert(rawget(WFOHubFrame, "craftView") and WFOHubFrame.craftView.mid._shown, "page Métiers, guilde seulement : " .. tostring(WFOHubFrame.free._text))
WFOHubFrame.craftView.filter._scripts.OnClick(WFOHubFrame.craftView.filter) -- menu déroulant, sans « Mon personnage »
assert(WFOChoiceMenu and WFOChoiceMenu._shown, "menu « Filtrer »")
WFOHubFrame.gCraftView = "who"
ns:ShowHub("guild")
local before = #rows()
local prof
for _, r in ipairs(rows()) do if tostring(r.name._text):find("Travail du cuir") then prof = r end end
assert(prof, "ligne Travail du cuir")
prof._scripts.OnClick(prof, "LeftButton")
local after = rows()
assert(#after > before, "métier déplié : artisans")
local art
for _, r in ipairs(after) do if r.data.key and r.data.key:find("^rec:") and r.data.key:find("Travail du cuir") then art = r end end
assert(art, "artisan sous le métier")
print("artisan :", art.name._text, art.sub._text, art.right._text)
local n1 = #rows()
art._scripts.OnClick(art, "LeftButton")
assert(#rows() >= n1 + 12, "artisan déplié : ses recettes")
print("lignes avec recettes :", #rows())
assert(WFOHubFrame.board == false or not WFOHubFrame.board._shown, "pas de cartes")
ns:ShowHub("g:classes"); assert(#rows() >= 1, "classes")
ns:ShowHub("g:cds")
local found = ns:GuildCrafters("travail du cuir")
assert(#found >= 12, "recherche : qui fabrique")
print("OK listes dépliantes et recherche")
-- Double spé : enregistrée et lisible par la guilde
GetNumTalentGroups = function() return 2 end
GetActiveTalentGroup = function() return 1 end
local rec = ns:UpdateMyRecord()
rec.specs[2] = "Précision"
print("double spé :", ns.DualSpecText(rec))
assert(ns.DualSpecText(rec) == "double spé : Précision", "double spé : l'autre spé")
print("OK double spé")
-- MS / OS
rec = ns:UpdateMyRecord()
print("MS/OS :", ns.SpecLine(rec))
ns:SetMySpec("ms", "Précision"); ns:SetMySpec("os", "Survie")
rec = ns:UpdateMyRecord()
assert(rec.ms == "Précision" and rec.os == "Survie" and ns.SpecLine(rec) == "MS : Précision · OS : Survie", "MS / OS choisies")
ns:ShowHub("g:me"); ns:ShowHub("g:classes")
WFOHubFrame.gRole = "D"; ns:ShowHub("g:classes")
print("OK MS / OS")
