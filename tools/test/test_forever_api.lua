-- Client Forever : les anciennes fonctions globales (GetGuildRosterInfo, GetPetHappiness, GetSkillLineInfo…)
-- manquent, l'addon passe par l'API de Forever (C_Club, C_PetInfo, C_StableInfo, C_SkillInfo, C_TradeSkillUI,
-- C_MerchantFrame, C_TooltipInfo, C_SpecializationInfo), comme l'interface de Blizzard pour Forever.
-- Puis le contrôle de l'API du jeu (/wfo verif) et sa trace dans la sauvegarde.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
for _, n in ipairs({ "GetGuildRosterInfo", "GetNumGuildTradeSkill", "GetGuildTradeSkillInfo", "GetPetHappiness", "GetPetLoyalty",
  "GetPetTrainingPoints", "GetPetFoodTypes", "GetStablePetInfo", "GetNumStableSlots", "GetNumSkillLines", "GetSkillLineInfo",
  "GetProfessions", "GetLootRollItemLink", "GetActiveTalentGroup", "GetActiveSpecGroup", "GetMerchantItemInfo",
  "GetNumTradeSkills", "GetTradeSkillCooldown" }) do _G[n] = nil end

-- Guilde de Forever : liste lue par C_Club (comme Blizzard_Communities/GuildRoster.lua)
Enum.ClubMemberPresence = { Unknown = 0, Online = 1, OnlineMobile = 2, Offline = 3, Away = 4, Busy = 5 }
local MEMBERS = {
  [101] = { name = "Drakotan-Hurlesang", guildRank = "Officier", guildRankOrder = 2, level = 60, zone = "Orgrimmar", memberNote = "",
    presence = 1, classID = 3, profession1Name = "Couture", profession1Rank = 250 },
  [102] = { name = "Thrallia", guildRank = "Membre", guildRankOrder = 4, level = 60, zone = "", presence = 3, classID = 5,
    profession1Name = "Enchantement", profession1Rank = 300, profession2Name = "Herboristerie", profession2Rank = 280 },
  [103] = { name = "Mobilia", guildRank = "Membre", guildRankOrder = 4, level = 42, presence = 2, classID = 1 },
}
C_Club = {
  GetGuildClubId = function() return 7 end,
  GetClubMembers = function(club) return club == 7 and { 101, 102, 103 } or {} end,
  GetMemberInfo = function(club, id) return club == 7 and MEMBERS[id] or nil end,
}
C_CreatureInfo = { GetClassInfo = function(id) return ({ [1] = { classFile = "WARRIOR" }, [3] = { classFile = "HUNTER" }, [5] = { classFile = "PRIEST" } })[id] end }
function GetNumGuildMembers() return 3 end

ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Contrôle de l'API fait en silence à la connexion, gardé dans la sauvegarde
check("contrôle de l'API à la connexion : gardé dans la sauvegarde", type(ns.db.apiCheck) == "table" and ns.db.apiCheck.n > 0)
check("listes embarquées : fonctions de Forever et anciennes de secours séparées",
  #ns.API_USED > 100 and #ns.API_FALLBACK > 10 and #ns.API_EVENTS > 50)
local inBoth = false
for _, a in ipairs(ns.API_USED) do for _, b in ipairs(ns.API_FALLBACK) do if a == b then inBoth = true end end end
check("aucune fonction dans les deux listes", not inBoth)

-- Liste de guilde par C_Club
local r = ns:GuildRoster()
local d1, d2, d3 = r["Drakotan-Hurlesang"], r["Thrallia-Hurlesang"], r["Mobilia-Hurlesang"]
check("C_Club : Drakotan officier (rang 1), chasseur, en ligne", d1 and d1.rankIndex == 1 and d1.class == "HUNTER" and d1.online == true and d1.rank == "Officier")
check("C_Club : Thrallia (nom sans royaume complété), prêtre, hors ligne", d2 and d2.class == "PRIEST" and d2.online == false and d2.rankIndex == 3)
check("C_Club : connecté sur l'appli mobile = pas en jeu", d3 and d3.online == false and d3.class == "WARRIOR")
check("liste complète (3 / 3)", ns.GuildRosterComplete())

-- Annuaire des métiers de la guilde par C_Club (métier 1 et 2 de chaque membre)
check("annuaire des métiers lu", ns:ReadGuildTradeSkills() == true)
local gp = ns:GuildDB().gameProfs or {}
local t = gp["Thrallia-Hurlesang"] or {}
check("Thrallia : Enchantement 300 et Herboristerie 280", #t == 2 and t[1].n == "Enchantement" and t[1].r == 300 and t[2].r == 280)
check("Drakotan : Couture 250", gp["Drakotan-Hurlesang"] and gp["Drakotan-Hurlesang"][1].r == 250)
check("membre sans métier : absent de l'annuaire", gp["Mobilia-Hurlesang"] == nil)

-- Familier : C_PetInfo (documentation de Forever : bonheur, loyauté, points d'entraînement, régime = liste)
function UnitExists(u) return u == "pet" or u == "player" end
C_PetInfo = {
  GetPetHappiness = function() return 2, 100, 1 end,
  GetPetLoyalty = function() return "Loyauté niveau 6" end,
  GetPetTrainingPoints = function() return 300, 120 end,
  GetPetFoodTypes = function() return { "Viande", "Poisson", 42 } end,
}
local s = ns:PetStatus()
check("familier : bonheur 2, dégâts 100 %, loyauté qui monte", s.happy == 2 and s.dmg == 100 and s.loyaltyRate == 1)
check("familier : loyauté lue", s.loyalty == "Loyauté niveau 6")
check("familier : 300 points d'entraînement, 120 dépensés", s.tpTotal == 300 and s.tpSpent == 120)
check("familier : régime Viande, Poisson (valeur non texte ignorée)", s.foods and #s.foods == 2 and s.foods[1] == "Viande" and s.foods[2] == "Poisson")

-- Écurie : C_StableInfo, case 1 = familier actuel, cases 2 à 1 + GetNumStableSlots() = écurie
local STABLE = { [1] = { name = "Griffe", icon = 1, level = 60, familyName = "Chat", loyaltyName = "Loyauté niveau 6" },
  [3] = { name = "Croc", icon = 2, level = 58, familyName = "Loup", loyaltyName = "Loyauté niveau 3" },
  [4] = { name = "Hors écurie", level = 1 } }
C_StableInfo = { GetNumStableSlots = function() return 2 end, GetStablePetInfo = function(i) return STABLE[i] end }
ns:ReadStable()
local st = ns:PetData().stable or {}
check("écurie : 2 familiers (case 4 au-delà des 2 places ignorée)", #st == 2)
check("écurie : familier actuel en case 0, Chat, niveau 60", st[1] and st[1].slot == 0 and st[1].name == "Griffe" and st[1].family == "Chat" and st[1].level == 60)
check("écurie : Croc, Loup, sa loyauté", st[2] and st[2].slot == 2 and st[2].family == "Loup" and st[2].loyalty == "Loyauté niveau 3")

-- Compétences : C_SkillInfo (fenêtre Compétences de Forever, Camelot/SkillsFrame.lua)
C_SkillInfo = {
  GetNumSkillLines = function() return 4 end,
  GetSkillLineInfo = function(i)
    return ({ { name = "Métiers", isHeader = true, isCollapsed = false },
      { name = "Couture", isHeader = false, rank = 250, maxRank = 300 },
      { name = "Compétences secondaires", isHeader = true, isCollapsed = true },
      { name = "Secourisme", isHeader = false, rank = 300, maxRank = 300 } })[i]
  end,
}
local lines = ns.SkillLines()
check("compétences : 4 lignes, en-têtes et repli lus", #lines == 4 and lines[1].header and not lines[3].expanded and lines[2].rank == 250 and lines[2].max == 300)
local profs = ns:PlayerProfessions()
check("métiers du joueur : Couture 250 / 300 (identifiant 11)", profs[11] and profs[11].rank == 250 and profs[11].max == 300)

-- Recettes : GetFilteredRecipeIDs (fenêtre des métiers de Blizzard) quand GetAllRecipeIDs manque
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.GetAllRecipeIDs = nil
C_TradeSkillUI.GetFilteredRecipeIDs = function() return { 18560, 3914 } end
C_TradeSkillUI.GetRecipeInfo = function(id) return { name = id == 18560 and "Étoffe lunaire" or "Chemise en lin brun", learned = true } end
C_TradeSkillUI.GetRecipeCooldown = function(id) if id == 18560 then return 3600, true, 0, 0 end return nil end
local ids = ns.RecipeIDs()
check("recettes : liste filtrée de la fenêtre servie en secours", #ids == 2 and ids[1] == 18560)
C_TradeSkillUI.GetAllRecipeIDs = function() return { 1, 2, 3 } end
check("recettes : GetAllRecipeIDs en premier s'il existe", #ns.RecipeIDs() == 3)
C_TradeSkillUI.GetAllRecipeIDs = nil

-- Temps de recharge d'une recette : C_TradeSkillUI.GetRecipeCooldown (secondes restantes)
ns:ReadCooldowns()
local cd = ns.db.cds and ns.db.cds[ns.charKey] or {}
check("étoffe lunaire : échéance dans 1 h (clé « moon »)", cd.moon and cd.moon.id == 18560 and cd.moon.e >= time() + 3590 and cd.moon.e <= time() + 3610)
check("recette sans temps de recharge : rien noté", cd.s3914 == nil)

-- Prix chez le marchand : C_MerchantFrame.GetItemInfo (table) quand GetMerchantItemInfo manque
GetLocale = function() return "frFR" end
function GetMerchantNumItems() return 1 end
function GetMerchantItemLink() return LINK(13404) end
function GetMerchantItemCostInfo() return 0 end
C_MerchantFrame = { GetItemInfo = function(i) return { price = 12345, name = "x" } end }
local gii = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id)
  if id == 13404 then return "Masque", LINK(13404), 4, 63, 58, "Armure", "Cuir", 1, "INVTYPE_HEAD" end
  return gii(id)
end
ns:ScanMerchant()
check("marchand : prix lu par C_MerchantFrame", tostring(ns.db.syncVendor[13404] or ""):match("^12345~") ~= nil)
GetLocale, C_Item.GetItemInfo = nil, gii

-- Jet de dés : lien de l'objet par les données d'infobulle quand GetLootRollItemLink manque
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetLootRollItem = function(id) return { hyperlink = LINK(13404), lines = {} } end
wipe(CHAT)
ns:AdviseRoll(1)
local said = table.concat(CHAT, "\n")
check("jet de dés : conseil donné à partir du lien de l'infobulle", said:find("Jet :") ~= nil)

-- Jeu de talents actif : C_SpecializationInfo.GetActiveSpecGroup
C_SpecializationInfo = { GetActiveSpecGroup = function() return 2 end }
check("double spé : second jeu de talents (clé « #2 »)", ns:TalentGroupKey():match("#2$") ~= nil)
C_SpecializationInfo = nil

-- /wfo verif : fonctions présentes, absentes, événements refusés par le client
ns.API_USED = { "CreateFrame", "C_PetInfo.GetPetLoyalty", "C_Fake.Nope", "NopeFunction" }
ns.API_EVENTS = { "PLAYER_LOGIN", "FAKE_EVENT" }
ns.API_FALLBACK = { "GetPetHappiness", "UnitName" }
ns.API_EVENTS_FALLBACK = { "OLD_EVENT" }
local reg = MockFrame.RegisterEvent
MockFrame.RegisterEvent = function(self, e)
  if e == "FAKE_EVENT" or e == "OLD_EVENT" then error('Attempt to register unknown event "' .. e .. '"') end
  return reg(self, e)
end
local res = ns:CheckGameAPI()
check("contrôle : 2 fonctions absentes (C_Fake.Nope, NopeFunction)", #res.miss == 2 and res.miss[1] == "C_Fake.Nope" and res.miss[2] == "NopeFunction")
check("contrôle : événement inconnu du client repéré", #res.missEv == 1 and res.missEv[1] == "FAKE_EVENT")
check("contrôle : anciennes fonctions de secours comptées à part (1 sur 3 présente)", res.nOld == 3 and #res.old + #res.oldEv == 2)
check("contrôle : gardé dans la sauvegarde", ns.db.apiCheck == res and res.n == 6)
wipe(CHAT)
SlashCmdList.WFOPTIMIZER("verif")
said = table.concat(CHAT, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
print("   " .. said:gsub("\n", "\n   "))
check("/wfo verif : 3 / 6 absents, noms listés", said:find("3 / 6 fonctions et événements de Forever absents", 1, true) and said:find("C_Fake.Nope, NopeFunction, FAKE_EVENT", 1, true))
check("/wfo verif : secours « 1 / 3 présentes »", said:find("1 / 3 présentes", 1, true) ~= nil)
ns.API_USED, ns.API_EVENTS = { "CreateFrame" }, { "PLAYER_LOGIN" }
wipe(CHAT); SlashCmdList.WFOPTIMIZER("check")
said = table.concat(CHAT, "\n")
check("/wfo check (anglais) : tout présent", said:find("2 fonctions et événements de Forever utilisés par l'addon, tous présents", 1, true) ~= nil)
MockFrame.RegisterEvent = reg

-- Aperçus 3D : fonctions de race ou de sexe lues sur les cadres du jeu (sans script à taper)
local function obj(methods) return setmetatable({ Hide = function() end }, { __index = methods }) end
local ACTOR = obj({ SetModelByUnit = function() end, SetCustomRace = function() end, SetGender = function() end })
local cf = CreateFrame
CreateFrame = function(kind, ...)
  if kind == "DressUpModel" then return obj({ SetUnit = function() end, TryOn = function() end, SetCustomRace = function() end }) end
  if kind == "ModelScene" then local f = obj({ CreateActor = function() return ACTOR end }); return f end
  return cf(kind, ...)
end
res = ns:CheckGameAPI()
check("3D : fonctions de race ou de sexe du modèle du personnage", res.model3d and res.model3d.dress and table.concat(res.model3d.dress, ",") == "SetCustomRace")
check("3D : celles du personnage de la scène, triées", res.model3d and res.model3d.actor and table.concat(res.model3d.actor, ",") == "SetCustomRace,SetGender")
wipe(CHAT); SlashCmdList.WFOPTIMIZER("verif")
said = table.concat(CHAT, "\n")
check("/wfo verif : ligne des aperçus 3D", said:find("modèle du personnage : SetCustomRace ; personnage de la scène : SetCustomRace, SetGender.", 1, true) ~= nil)
CreateFrame = cf

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
