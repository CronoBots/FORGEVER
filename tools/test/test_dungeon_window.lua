-- Fenêtre du donjon : instance reconnue, aile choisie (nom d'instance, cible), boss et butin utile, boss vaincus
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local clean = function(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
INSIDE, ZONE, INAME = false, "Maleterres de l'est", ""
IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
GetRealZoneText = function() return ZONE end
GetInstanceInfo = function() return INAME, "party", 1 end
GetSubZoneText = function() return "" end
check("module chargé", ns.UpdateDungeonWindow ~= nil)
-- Le jeu bloque tout addon qui s'abonne au journal de combat : jamais
local src = io.open("WowForeverOptimizer_Perso/DungeonWindow.lua"):read("a")
check("pas d'abonnement au journal de combat", not src:find('"COMBAT_LOG_EVENT', 1, true))
ns:UpdateDungeonWindow()
check("hors instance : pas de fenêtre", not (WFODungeonFrame and WFODungeonFrame._shown))
INSIDE, ZONE, INAME = true, "Stratholme", "Stratholme - Entrée de service"
ns:UpdateDungeonWindow()
local st = ns._DungeonState
check("Stratholme reconnu, aile mort-vivante (entrée de service)", st.parent == 2017 and st.wing == 2)
check("fenêtre ouverte", WFODungeonFrame and WFODungeonFrame._shown)
print("titre :", clean(WFODungeonFrame.title._text), "|", clean(WFODungeonFrame.sub._text))
local function lines()
  local t = {}
  for _, b in ipairs(WFODungeonFrame.lines) do if b._shown then t[#t + 1] = clean(b.text._text) .. " " .. clean(b.right._text) end end
  return t
end
local l = lines()
for i = 1, math.min(8, #l) do print("  " .. l[i]) end
check("boss et objets listés", #l >= 3)
-- Boss vaincu : grisé, ses objets repliés
InCombatLockdown = function() return false end
FireEvent("BOSS_KILL", 0, ns.NpcName(10440))
check("Baron Rivendare marqué vaincu", st.killed[10440] == true)
-- Aile changée à la main
INAME = "Stratholme"
st.wing = 1; ns:RefreshDungeonWindow()
check("aile vivante affichée", clean(WFODungeonFrame.title._text):find("Vivante") ~= nil)
-- Repli
ns.db.dungeonWin = { folded = true }; ns:RefreshDungeonWindow()
local shown = 0
for _, b in ipairs(WFODungeonFrame.lines) do if b._shown then shown = shown + 1 end end
check("repliée : titre seul", shown == 0)
ns.db.dungeonWin.folded = false
-- Sortie
INSIDE = false; ns:UpdateDungeonWindow()
check("en sortant : fenêtre fermée", not WFODungeonFrame._shown)
if fails > 0 then os.exit(1) end
