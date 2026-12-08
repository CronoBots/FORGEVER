-- Recettes lues quand le joueur ouvre sa fenêtre de métier (jamais d'ouverture automatique : action protégée)
-- + annuaire des métiers de la guilde (membres sans l'addon)
dofile("tools/test/test_drakotan.lua")
local opened, closed = 0, 0
function GetProfessions() return 1, 2, nil, nil, 5, nil end
local P = { [1] = { "Travail du cuir", "", 300, 300, 0, 0, 165 }, [2] = { "Dépeçage", "", 300, 300, 0, 0, 393 }, [5] = { "Cuisine", "", 150, 225, 0, 0, 185 } }
function GetProfessionInfo(i) return table.unpack(P[i]) end
current = nil
C_TradeSkillUI = {
  OpenTradeSkill = function(line) opened = opened + 1; current = line; C_Timer.After(0.1, function() FireEvent("TRADE_SKILL_SHOW"); FireEvent("TRADE_SKILL_LIST_UPDATE") end) return true end,
  CloseTradeSkill = function() closed = closed + 1; current = nil end,
  GetBaseProfessionInfo = function() return { professionName = current == 165 and "Travail du cuir" or "Dépeçage" } end,
  GetAllRecipeIDs = function() if current == 165 then return { 101, 102, 103 } end return {} end,
  GetRecipeInfo = function(id) return { learned = true } end,
  GetRecipeSchematic = function(id) return { outputItemID = 15000 + id } end,
}
function InCombatLockdown() return false end
-- Annuaire du jeu : un forgeron sans l'addon
function QueryGuildRecipes() C_Timer.After(0.1, function() FireEvent("GUILD_TRADESKILL_UPDATE") end) end
local GT = { { 164, false, "", "Forge" }, { nil, nil, nil, nil, 0, 0, 0, "Sansaddon", "Sansaddon-Hurlesang", "MAGE", false, "", 285 } }
function GetNumGuildTradeSkill() return #GT end
function GetGuildTradeSkillInfo(i) local r = GT[i]; return r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13] end
FireEvent("PLAYER_LOGIN"); for _ = 1, 40 do RunTimers() end
print("fenêtres ouvertes / refermées par l'addon :", opened, closed)
local autoOpened = opened
-- Le joueur ouvre lui-même sa fenêtre de Travail du cuir : lecture à ce moment-là
current = 165; FireEvent("TRADE_SKILL_SHOW"); FireEvent("TRADE_SKILL_LIST_UPDATE"); for _ = 1, 10 do RunTimers() end
local rec = ns:MyChars()[ns.GuildFullName(UnitName("player"))]
print("recettes cuir :", rec and rec.recipes["Travail du cuir"])
local gp = (ns:GuildDB().gameProfs or {})["Sansaddon-Hurlesang"]
print("annuaire du jeu :", gp and gp[1].n, gp and gp[1].r)
local all = {}
for _, p in ipairs(ns:GuildProfessions()) do all[#all + 1] = ns.ShortName(p.name) .. ":" .. p.n .. (p.addon and "" or "*") end
table.sort(all); print("métiers de la guilde :", table.concat(all, " "))
-- /wfo recettes : toujours aucune ouverture par l'addon
ns:AutoScanRecipes(true); for _ = 1, 10 do RunTimers() end
print("ouverture par /wfo recettes :", opened == 0 and "non (OK)" or "oui")
local ok = autoOpened == 0 and opened == 0 and closed == 0 and rec.recipes["Travail du cuir"] == "i15101,i15102,i15103" and gp and gp[1].n == "Forge"
print(ok and "RECETTES OK" or "ÉCHEC")
