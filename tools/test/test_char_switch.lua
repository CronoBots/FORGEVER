-- Changement de personnage (déconnexion, puis connexion sur un reroll, puis retour) : chaque personnage retrouve
-- SES données et rien de l'autre ; tes autres personnages restent connus comme les tiens (pas comme « toi »).
-- La sauvegarde est gardée d'une session à l'autre comme en jeu (copie de WFO_DB, nouveau chargement de l'addon).
local function deepcopy(t, seen)
  if type(t) ~= "table" then return t end
  seen = seen or {}
  if seen[t] then return seen[t] end
  local c = {}; seen[t] = c
  for k, v in pairs(t) do if type(v) ~= "function" then c[deepcopy(k, seen)] = deepcopy(v, seen) end end
  return c
end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local DRAKO = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang", guid = "Player-1-0000000A" }
local ZORK = { class = "MAGE", level = 60, faction = "Horde", name = "Zork", surname = "Ombrelune", guid = "Player-1-0000000B" }
local function login(p)
  local saved = WFO_DB and deepcopy(WFO_DB)
  dofile("tools/test/wowmock.lua")
  for k in pairs(_G) do if type(k) == "string" and k:match("^WFO") then _G[k] = nil end end
  WFO_DB = saved
  PLAYER = { class = p.class, level = p.level, faction = p.faction, name = p.name, surname = p.surname }
  function GetTime() return NOW end
  GetRealmName = function() return "" end
  GetNormalizedRealmName = function() return "" end
  UnitGUID = function(u) if u == "player" then return p.guid end return nil end
  local n = LoadAddon("WowForeverOptimizer")
  FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return n
end
local DK, ZK = "Drakotan Hurlesang-", "Zork Ombrelune-"

-- Session 1 : Drakotan
print("— Connexion : Drakotan Hurlesang")
ns = login(DRAKO)
check("clé de Drakotan", ns.charKey == DK)
ns:SetOverride("HUNTER_MM")
ns:TalentPlan()["1:1"] = 5
ns:MyInventory().bank = { [2589] = 7 }
ns.db.cds = { [DK] = { transmute = { e = 0 } } }
ns:Wishlist()[15045] = true
ns:TrainerBlocked()[12345] = "Requiert Amical"
ns.db.crafts = { [15045] = { n = "Armure", p = "Travail du cuir", by = { [DK] = true } } }
ns:UpdateMyRecord()
ns:WriteSync()
check("sa fiche à son nom", ns:MyChars()["Drakotan Hurlesang"] and ns:MyChars()["Drakotan Hurlesang"].class == "HUNTER")

-- Session 2 : reroll Zork (même compte, même sauvegarde)
print("— Connexion : Zork Ombrelune")
ns = login(ZORK)
check("clé de Zork", ns.charKey == ZK)
check("nom pour la guilde : Zork Ombrelune", ns.GuildMe() == "Zork Ombrelune")
check("spé : pas le choix de Drakotan (Précision)", not ns:HasOverride() and ns.PROFILES[select(2, ns:GetProfile())].class == "MAGE")
check("plan de talents vide (pas celui de Drakotan)", ns:TalentPlan()["1:1"] == nil)
check("liste d'envies vide", next(ns:Wishlist()) == nil)
check("refus des maîtres de métier : pas ceux de Drakotan", ns:TrainerBlocked()[12345] == nil)
check("banque : celle de Zork vide, celle de Drakotan gardée",
  next(ns:MyInventory().bank or {}) == nil and ns:Inventories()[DK].bank[2589] == 7)
local cd
for _, r in ipairs(ns:AllCooldowns()) do if r.key == "transmute" then cd = r end end
check("cooldown de Drakotan : affiché à son nom, comme un de tes personnages", cd and cd.who == "Drakotan Hurlesang" and cd.mine)
local who = ns.HubCraftersOf(15045); print("  artisans :", #who, table.concat(who, ", "))
check("artisan : « Drakotan » (ton reroll), pas « toi »", #who == 1 and who[1] == "Drakotan")
local rec = ns:UpdateMyRecord()
check("fiche de Zork : mage, à son nom", ns:MyChars()["Zork Ombrelune"] == rec and rec.class == "MAGE")
check("fiche de Drakotan intacte", ns:MyChars()["Drakotan Hurlesang"].class == "HUNTER")
check("Drakotan reconnu comme ton personnage", ns:IsMyCharName("Drakotan Hurlesang", "HUNTER"))
ns:WriteSync()
local s = ns.db.syncChars
check("export vers le site : une entrée par personnage, chacune la sienne",
  s["Drakotan Hurlesang"] and s["Drakotan Hurlesang"]:find("^WFO2|HUNTER|") and s["Zork Ombrelune"] and s["Zork Ombrelune"]:find("^WFO2|MAGE|"))
check("noms de famille retenus pour chacun", ns.db.surnames[DRAKO.guid] == "Hurlesang" and ns.db.surnames[ZORK.guid] == "Ombrelune")
ns:SetOverride("MAGE_FROST")

-- Session 3 : retour sur Drakotan
print("— Connexion : Drakotan Hurlesang (retour)")
ns = login(DRAKO)
check("clé de Drakotan", ns.charKey == DK)
check("sa spé (Précision) retrouvée", select(2, ns:GetProfile()) == "HUNTER_MM")
check("son plan de talents, sa liste d'envies, ses refus retrouvés",
  ns:TalentPlan()["1:1"] == 5 and ns:Wishlist()[15045] and ns:TrainerBlocked()[12345] ~= nil)
check("sa banque retrouvée", ns:MyInventory().bank[2589] == 7)
check("artisan : « toi » à nouveau", ns.HubCraftersOf(15045)[1] == "toi")
check("le choix de spé de Zork reste à Zork", ns.db.override[ZK] == "MAGE_FROST")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("CHANGEMENT DE PERSONNAGE OK") end
