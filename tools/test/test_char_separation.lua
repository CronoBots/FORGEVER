-- Plusieurs personnages sur le compte : ce qui appartient à un personnage (ou à un jeu de talents) reste à lui.
--  * refus des maîtres de métier (réputation…) propres à chaque personnage ; recettes vues chez un maître réunies
--  * double spé : choix de spé, plan de talents et build suivi propres à chaque jeu de talents
--  * tes personnages vus dans la guilde ne sont pas listés deux fois (artisans, enchanteurs)
--  * métier abandonné : plus compté ni partagé ; export vers le site : une seule entrée par personnage
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function GetTime() return NOW end
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local A = ns.charKey

-- 1) Maîtres de métier : refus propre au personnage, offres réunies
ns:TrainerBlocked()[12345] = "Requiert Amical auprès de la Cabale"
ns.charKey = "Autre-"
check("autre personnage : pas de refus hérité", ns:TrainerBlocked()[12345] == nil)
ns.charKey = A
check("même personnage : refus gardé", ns:TrainerBlocked()[12345] ~= nil)
check("ancienne liste commune abandonnée", ns.db.trainerBlocked == nil)
UnitGUID = function(u) if u == "npc" then return "Creature-0-0-0-0-3007-0000" end return "Player-1" end
local realUnitName = UnitName
UnitName = function(u) if u == "npc" then return "Una" end return realUnitName(u) end
local SERV = { { "Travail du cuir (artisan)", "used" } }
GetNumTrainerServices = function() return #SERV end
GetTrainerServiceInfo = function(i) return SERV[i][1], "", SERV[i][2] end
ns.Print = function() end
ns:ReadProfessionTrainer()
SERV = { { "Armure en cuir épais", "available" } }
ns:ReadProfessionTrainer()
local o = ns.db.trainerOffers[3007]
check("offres du maître réunies d'une visite à l'autre", o and o.n["Travail du cuir (artisan)"] and o.n["Armure en cuir épais"])
UnitName = realUnitName

-- 2) Double spé : chaque jeu de talents a son choix de spé, son plan et son build
local group = 1
GetActiveTalentGroup = function() return group end
ns:SetOverride("HUNTER_MM")
ns:TalentPlan()["1:1"] = 5
group = 2; ns:InvalidateCaches("profil")
check("second jeu de talents : clé à part", ns:TalentGroupKey() == A .. "#2")
check("second jeu : pas le choix de spé du premier", not ns:HasOverride())
check("second jeu : plan de talents vide (pas celui du premier)", ns:TalentPlan()["1:1"] == nil)
ns:SetOverride("HUNTER_SV")
group = 1; ns:InvalidateCaches("profil")
check("retour au premier jeu : son choix et son plan intacts", select(2, ns:GetProfile()) == "HUNTER_MM" and ns:TalentPlan()["1:1"] == 5)
group = 2; ns:InvalidateCaches("profil")
check("second jeu : son propre choix", select(2, ns:GetProfile()) == "HUNTER_SV")
group = 1; ns:SetOverride(nil); group = 2; ns:SetOverride(nil); group = 1
ns:InvalidateCaches("profil")

-- 3) Tes personnages vus dans la guilde : une seule fois
local chars = ns:MyChars()
chars["Drakotan Hurlesang"] = chars["Drakotan Hurlesang"] or { class = "HUNTER", guild = "Les Forever" }
chars["Zork Ombrelune"] = { class = "MAGE", guild = "Les Forever" }
local ITEM = 15045
ns.db.crafts = ns.db.crafts or {}
ns.db.crafts[ITEM] = { n = "Armure", p = "Travail du cuir", by = { [A] = true, ["Zork-"] = true }, r = { [2318] = 1 } }
local realMembers = ns.GuildMembers
ns.GuildMembers = function() return {
  ["Drakotan Hurlesang"] = { class = "HUNTER", recipes = { ["Travail du cuir"] = "i" .. ITEM } },
  ["Zork Ombrelune"] = { class = "MAGE", recipes = { ["Travail du cuir"] = "i" .. ITEM } },
  ["Garrosh Hurlenfer"] = { class = "WARRIOR", recipes = { ["Travail du cuir"] = "i" .. ITEM } } } end
local who = ns.HubCraftersOf(ITEM)
print("  artisans :", table.concat(who, ", "))
local n = {}
for _, x in ipairs(who) do n[x] = (n[x] or 0) + 1 end
check("toi une seule fois, ton reroll une seule fois, le membre de la guilde aussi",
  #who == 3 and n["toi"] == 1 and n["Zork"] == 1 and n["Garrosh Hurlenfer"] == 1)
check("nom de la guilde reconnu comme tien (nom complet ou prénom seul)", ns:IsMyCharName("Drakotan Hurlesang") and ns:IsMyCharName("Zork Ombrelune")
  and not ns:IsMyCharName("Garrosh Hurlenfer"))
ns.GuildMembers = realMembers

-- 4) Métier abandonné (lecture complète des métiers : Travail du cuir et Dépeçage) : plus compté ni partagé
ns.db.crafts[99001] = { n = "Robe", p = "Couture", by = { [A] = true, ["Zork-"] = true }, r = { [2589] = 2 } }
local rec = ns:UpdateMyRecord()
rec.recipes["Couture"] = "i99001"
rec = ns:UpdateMyRecord()
check("métier abandonné : plus parmi les artisans (tes autres personnages gardés)", ns.db.crafts[99001].by[A] == nil and ns.db.crafts[99001].by["Zork-"])
check("métier abandonné : recettes plus partagées avec la guilde", rec.recipes["Couture"] == nil)
check("métier encore là : gardé", ns.db.crafts[ITEM].by[A] == true)

-- 5) Export : une seule entrée par personnage
ns.db.syncChars = { ["Drakotan"] = "WFO2|ancien" }
local realMe = ns.GuildMe
ns.GuildMe = function() return "Drakotan Hurlesang" end
ns:WriteSync()
check("nom complet lu : l'entrée au prénom seul est retirée", ns.db.syncChars["Drakotan"] == nil and ns.db.syncChars["Drakotan Hurlesang"] ~= nil)
ns.GuildMe = function() return nil end
local realInGuild = IsInGuild
IsInGuild = function() return false end
ns:WriteSync()
check("nom complet pas lu : l'entrée au nom complet est mise à jour (pas de doublon)", ns.db.syncChars["Drakotan"] == nil)
IsInGuild = realInGuild
ns.GuildMe = realMe

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("SÉPARATION OK") end
