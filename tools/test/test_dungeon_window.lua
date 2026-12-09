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
local src = io.open("WowForeverOptimizer/DungeonWindow.lua"):read("a")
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
-- Groupe : un guerrier de la guilde avec l'addon, sans équipement → le butin lui sert
local mates = ns:GuildMembers()
mates["Kern Blyethuf-"] = { class = "WARRIOR", level = 60, spec = "Guerrier – Armes", gear = string.rep("0.0,", 18) .. "0.0" }
ns.GuildMembers = function() return mates end
IsInGroup = function() return true end; IsInRaid = function() return false end
UnitExists = function(u) return u == "party1" or u == "player" end
UnitIsUnit = function(a, b) return a == b end
local oldUnitName = UnitName
UnitName = function(u) if u == "party1" then return "Kern Blyethuf" end return oldUnitName(u) end
local oldUnitClass = UnitClass
UnitClass = function(u) if u == "party1" then return "Guerrier", "WARRIOR" end return oldUnitClass(u) end
local grp = ns:GroupMembersWithAddon()
check("membre du groupe avec l'addon trouvé", #grp == 1 and grp[1].rec.class == "WARRIOR")
local someArmor
for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id); if d and d.loc == "INVTYPE_CHEST" and d.cls == 4 and d.sub == 4 and d.req >= 55 then someArmor = id; break end end
check("plaques : utile au guerrier", someArmor and ns:MemberUpgrade(grp[1].rec, someArmor) ~= nil)
check("plaques : inutile à un mage", someArmor and ns:MemberUpgrade({ class = "MAGE", level = 60, spec = "", gear = grp[1].rec.gear }, someArmor) == nil)
ns:RefreshDungeonWindow()
local txt = table.concat(lines(), "\n")
check("ligne « Utile au groupe » ou « aussi : »", txt:find("Utile au groupe", 1, true) or txt:find("aussi :", 1, true))
check("sous-titre : membres du groupe", clean(WFODungeonFrame.sub._text):find("du groupe avec l'addon", 1, true) ~= nil)
local LL = table.concat(lines(), "\n")
check("quêtes : état et donneur", LL:find("à prendre", 1, true) and LL:find("Donnée par", 1, true))
IsInGroup = function() return false end
-- Alerte avant un boss : cible = boss vivant qui peut faire tomber une amélioration → bandeau une seule fois
InCombatLockdown = function() return false end
local bossNpc
for _, g in ipairs(ns:InstanceContent(st.zid)) do
  if g.kind == "boss" and g.npc and ns.NpcName(g.npc) then
    for _, x in ipairs(g.items or {}) do if x.wear and x.gain > 0.05 and ns:IsOpen(x.d) then bossNpc = bossNpc or g.npc end end
  end
end
local oldGUID, oldDead = UnitGUID, UnitIsDead
UnitGUID = function(u) if u == "target" then return "Creature-0-0-0-0-" .. tostring(bossNpc) .. "-0000" end return oldGUID and oldGUID(u) end
UnitIsDead = function() return false end
FireEvent("PLAYER_TARGET_CHANGED")
check("alerte affichée pour le boss ciblé", bossNpc and WFOBossAlert and WFOBossAlert._shown and st.alerted[bossNpc])
check("alerte : nom du boss et objet", WFOBossAlert and clean(WFOBossAlert.title._text) == ns.NpcName(bossNpc) and clean(WFOBossAlert.line._text):find("+", 1, true))
check("ligne du boss mise en avant", st.focus == bossNpc)
WFOBossAlert:Hide(); FireEvent("PLAYER_TARGET_CHANGED")
check("une seule alerte par boss", not WFOBossAlert._shown)
-- Monstre ordinaire survolé (presque tous les survols) : sortie immédiate, rien n'est recalculé
local calls, oldGM = 0, ns.GroupMembersWithAddon
ns.GroupMembersWithAddon = function(...) calls = calls + 1; return oldGM(...) end
UnitGUID = function(u) if u == "mouseover" then return "Creature-0-0-0-0-99999-0000" end return oldGUID and oldGUID(u) end
FireEvent("UPDATE_MOUSEOVER_UNIT")
check("monstre ordinaire survolé : fenêtre du donjon pas recalculée", calls == 0)
st.alerted = {}; st.focus = nil; WFOBossAlert:Hide()
UnitGUID = function(u) if u == "mouseover" then return "Creature-0-0-0-0-" .. tostring(bossNpc) .. "-0000" end return oldGUID and oldGUID(u) end
FireEvent("UPDATE_MOUSEOVER_UNIT")
check("boss survolé : alerte toujours donnée", calls > 0 and WFOBossAlert._shown)
ns.GroupMembersWithAddon = oldGM
UnitGUID, UnitIsDead = oldGUID, oldDead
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
-- Spé du personnage : nommée dans le sous-titre, et suivie quand elle change (talents, double spé, choix)
local spec0 = ns.SpecOnly(ns:GetProfile().name)
ns:RefreshDungeonWindow()
check("sous-titre : la spé utilisée pour les gains", clean(WFODungeonFrame.sub._text):find(spec0, 1, true) == 1)
ns:SetOverride("PALADIN_PROT")
RunTimers()
check("spé changée (Protection) : fenêtre recalculée pour la nouvelle spé", clean(WFODungeonFrame.sub._text):find("^Protection") ~= nil)
ns:SetOverride(nil)
FireEvent("ACTIVE_TALENT_GROUP_CHANGED")
RunTimers()
check("changement de jeu de talents : fenêtre suivie", clean(WFODungeonFrame.sub._text):find(spec0, 1, true) == 1)
-- Réglage « Ouvrir la fenêtre du donjon en entrant » coupé : pas d'ouverture seule, donjon suivi quand même
local function reenter() INSIDE = false; ns:UpdateDungeonWindow(); INSIDE = true; ns:UpdateDungeonWindow() end
ns.opts.dungeonWindow = false
reenter()
check("réglage coupé : fenêtre pas ouverte en entrant", not WFODungeonFrame._shown)
check("réglage coupé : donjon suivi quand même (boss vaincus, alertes)", st.parent == 2017)
ns:UpdateDungeonWindow(true)
check("/wfo donjon : ouverte sur demande", WFODungeonFrame._shown)
ns:UpdateDungeonWindow()
check("ouverte à la main : reste ouverte (changement de sous-zone)", WFODungeonFrame._shown)
ns.opts.dungeonWindow = true
reenter()
check("réglage remis : ouverte en entrant", WFODungeonFrame._shown)
-- Croix : clic simple = fermée pour cette instance, conseil la première fois ; Maj + clic = plus d'ouverture seule
local close = WFODungeonFrame.btns[1]
local said = {}
local print0 = ns.Print
ns.Print = function(m) said[#said + 1] = m end
close:GetScript("OnClick")(close)
check("croix : fermée, réglage gardé", not WFODungeonFrame._shown and ns.opts.dungeonWindow == true)
check("première fermeture : comment ne plus la voir s'ouvrir seule", said[1] and said[1]:find("Maj + clic", 1, true) ~= nil)
ns:UpdateDungeonWindow()
check("fermée : pas rouverte dans la même instance", not WFODungeonFrame._shown)
reenter()
said = {}
close:GetScript("OnClick")(close)
check("conseil donné une seule fois", #said == 0)
reenter()
IsShiftKeyDown = function() return true end
close:GetScript("OnClick")(close)
IsShiftKeyDown = function() return false end
check("Maj + clic sur la croix : fermée, plus d'ouverture seule en entrant", not WFODungeonFrame._shown and ns.opts.dungeonWindow == false
  and said[1] and said[1]:find("ne s'ouvrira plus seule", 1, true) ~= nil)
reenter()
check("instance suivante : pas rouverte", not WFODungeonFrame._shown)
ns.Print = print0
ns.opts.dungeonWindow = true
-- Noms des boss reçus après coup : jamais de réouverture forcée (Items.lua)
check("noms des boss reçus : pas de réouverture forcée", not ns.UpdateDungeonWindow or not io.open("WowForeverOptimizer/Items.lua"):read("*a"):find("UpdateDungeonWindow, ns, true", 1, true))

-- Sortie
INSIDE = false; ns:UpdateDungeonWindow()
check("en sortant : fenêtre fermée", not WFODungeonFrame._shown)
if fails > 0 then os.exit(1) end
