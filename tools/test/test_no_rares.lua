-- Première détection des rares et trésors, retirée le 08/12/2026 : ses restes dans la sauvegarde sont nettoyés et rien n'en
-- revient dans FORGEVER lui-même. Depuis le 23/12/2026 (demande du joueur), les rares sont un module à part, FORGEVER_Rares
-- (test_rares.lua) : décoché, l'addon n'a plus ni page, ni réglage, ni écoute. Les noms français des PNJ (sources des objets) s'apprennent
-- toujours en les croisant.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
function GetTime() return NOW end
-- Sauvegarde d'une version d'avant : réglages, journaux et envoi au site des rares et trésors
WFO_DB = {
  opts = { rareAlert = true, rareSound = true, treasureAlert = true, rareShare = true, rareMark = true },
  rares = { [462] = { name = "Vultros", n = 2, t = 1 } },
  treasures = { ["Coffre@Tanaris"] = { name = "Coffre", n = 1 } },
  syncRares = "WFOR1^^R;462;Vultros",
  optsV = 8,
}
MODULES_OFF = { FORGEVER_Rares = true }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local db = ns.db

-- 1) Sauvegarde nettoyée
check("réglages des rares et trésors effacés", db.opts.rareAlert == nil and db.opts.rareSound == nil and db.opts.treasureAlert == nil
  and db.opts.rareShare == nil and db.opts.rareMark == nil)
check("journaux des rares et trésors effacés", db.rares == nil and db.treasures == nil)
check("plus d'envoi des rares au site", db.syncRares == nil)

-- 2) Plus aucun code de détection
check("plus de détection (unités, minimap, base des rares)", ns.CheckRareUnit == nil and ns.CheckVignettes == nil and ns.RareLog == nil
  and ns.RareInfo == nil and ns.RARES_DB == nil and ns.InitRares == nil and ns.SyncRaresString == nil)
local vignette = false
for f in pairs(EVENT_FRAMES) do
  if f._events.VIGNETTE_MINIMAP_UPDATED or f._events.VIGNETTES_UPDATED then vignette = true end
end
check("aucune écoute des icônes de la minimap", not vignette)
check("réglages par défaut : plus d'alerte de rare ni de trésor", ns.DEFAULT_OPTS.rareAlert == nil and ns.DEFAULT_OPTS.rareSound == nil
  and ns.DEFAULT_OPTS.treasureAlert == nil)
local left = {}
for _, f in ipairs({ "Options.lua", "Usage.lua", "Hub.lua", "Main.lua", "Export.lua" }) do
  local src = io.open("FORGEVER/" .. f, "r"):read("a")
  if src:find("rareAlert", 1, true) or src:find("treasureAlert", 1, true) or src:find("Monstres rares", 1, true) then left[#left + 1] = f end
end
check("réglages et menus : plus de rares ni de trésors" .. (#left > 0 and (" (encore dans " .. table.concat(left, ", ") .. ")") or ""), #left == 0)

-- 3) Fenêtre : plus de page « Monstres rares », la commande ne l'ouvre plus
ns:ShowHub("home")
local hub = WFOHubFrame
check("menu : plus de « Monstres rares »", hub.navButtons.rares == nil and hub.navButtons.instances ~= nil)
ns:ShowHub("rares")
check("ancienne page demandée : page d'accueil", hub.page == "home")
CHAT = {}
local ok = pcall(SlashCmdList.WFOPTIMIZER, "rares")
check("/wfo rares : pas d'erreur, pas de page des rares", ok and hub.page ~= "rares")

-- 4) Noms français des PNJ : toujours appris en les croisant (survol)
local NPC = 446
UnitExists = function() return true end
UnitGUID = function(u) if u == "mouseover" then return "Creature-0-0-0-0-" .. NPC .. "-0000" end return nil end
local realUnitName = UnitName
UnitName = function(u) if u == "mouseover" then return "Cogneur de Rougecrête" end return realUnitName(u) end
FireEvent("UPDATE_MOUSEOVER_UNIT")
check("nom du PNJ appris au survol", db.npcNames and db.npcNames[NPC] == "Cogneur de Rougecrête")
UnitName = realUnitName

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RARES RETIRÉS OK") end
