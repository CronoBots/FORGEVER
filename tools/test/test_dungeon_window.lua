-- Fenêtre du donjon : instance reconnue, aile choisie (nom d'instance, cible), boss et butin utile, boss vaincus
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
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
local src = io.open("FORGEVER/DungeonWindow.lua"):read("a")
check("pas d'abonnement au journal de combat", not src:find('"COMBAT_LOG_EVENT', 1, true))
ns:UpdateDungeonWindow()
check("hors instance : pas de fenêtre", not (WFODungeonFrame and WFODungeonFrame._shown))
INSIDE, ZONE, INAME = true, "Stratholme", "Stratholme - Entrée de service"
ns:UpdateDungeonWindow()
local st = ns._DungeonState
check("Stratholme reconnu, aile mort-vivante (entrée de service)", st.parent == 2017 and st.wing == 2)
check("fenêtre ouverte", WFODungeonFrame and WFODungeonFrame._shown)
print("titre :", clean(WFODungeonFrame.title._text), "|", clean(WFODungeonFrame.count._text))
local function lines()
  local t = {}
  for _, b in ipairs(WFODungeonFrame.lines) do if b._shown then t[#t + 1] = clean(b.text._text) .. " " .. clean(b.right._text) .. " " .. clean(b.sub._text) .. " " .. clean(b.side._text) end end
  return t
end
local l = lines()
for i = 1, math.min(8, #l) do print("  " .. l[i]) end
check("boss et objets listés", #l >= 3)
check("une partie « Pour toi », au nom de la spé", l[1]:find("^Pour toi") and l[1]:find(ns.SpecOnly(ns:GetProfile().name), 1, true))
check("noms des objets sans crochets", not table.concat(l, "\n"):find("[", 1, true))
local function heads() local t = {}; for _, h in ipairs(WFODungeonFrame.heads) do if h._shown then t[#t + 1] = h end end return t end
local H = heads()
check("un portrait par boss, aucun vaincu", #H > 2 and clean(WFODungeonFrame.count._text) == "Boss 0 / " .. #H and not H[1].check._shown)
-- Le plus gros gain d'abord, et jamais plus de 6 objets avant « autres objets »
local gains, last, tri = 0, 1e9, true
for _, b in ipairs(WFODungeonFrame.lines) do
  local e = b._shown and b.npc and rawget(b, "entry")
  if e and e.gain then gains = gains + 1; tri = tri and e.gain <= last; last = e.gain end
end
check("tes objets : le plus gros gain d'abord, 6 au plus", gains > 0 and gains <= 6 and tri)
local function moreRow(key) for _, b in ipairs(WFODungeonFrame.lines) do if b._shown and b.more == key then return b end end end
local m = moreRow("allMine")
if m then
  m:GetScript("OnClick")(m, "LeftButton"); local n = 0
  for _, b in ipairs(WFODungeonFrame.lines) do if b._shown and b.npc then n = n + 1 end end
  check("« autres objets » : déplie la liste", st.allMine and n > 6 and n <= 14 and clean(moreRow("allMine").text._text):find("Réduire", 1, true))
  m = moreRow("allMine"); m:GetScript("OnClick")(m, "LeftButton")
  check("« Réduire » : la replie", not st.allMine)
else check("« autres objets » présent", false) end
-- Portrait d'un boss : un clic ouvre son butin dans la grande fenêtre
local opened; local open0 = ns._OpenInstance
ns._OpenInstance = function(z, tab, npc) opened = z == st.zid and tab == "boss" and npc end
H[1]:GetScript("OnEnter")(H[1]); H[1]:GetScript("OnClick")(H[1]); ns._OpenInstance = open0
check("clic sur un portrait : son butin", opened == H[1].npc)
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
check("partie « Pour le groupe », avec le nombre de membres qui ont l'addon", txt:find("Pour le groupe 1 avec l'addon", 1, true))
check("gain d'un membre du groupe", txt:find("Kern +", 1, true))
local LL, giver = table.concat(lines(), "\n"), false
for _, b in ipairs(WFODungeonFrame.lines) do if b._shown and b.extra then giver = giver or table.concat(b.extra, "\n"):find("Donnée par", 1, true) end end
check("quêtes : état sur la ligne, donneur au survol", LL:find("à prendre", 1, true) and giver)
-- Arme à deux mains : sa main gauche n'est pas libre (une arme à une main annonçait tout son score en gain)
local two, one
for id in pairs(ns.ITEMS_DB) do local d = ns.DBItem(id)
  if d and d.req == 60 and d.q == 4 and d.cls == 2 and ns.ClassCanWear(d, "WARRIOR", 60) then
    if d.loc == "INVTYPE_2HWEAPON" then two = two and math.min(two, id) or id elseif d.loc == "INVTYPE_WEAPON" then one = one and math.min(one, id) or id end
  end
end
local arms = { class = "WARRIOR", level = 60, spec = "Guerrier – Armes", gear = string.rep("0.0,", 18) .. "0.0" }
local bare = ns:MemberUpgrade(arms, one)
arms.gear = string.rep("0.0,", 15) .. two .. ".0,0.0,0.0,0.0"
local withTwo = ns:MemberUpgrade(arms, one)
check("arme à une main pour qui porte une arme à deux mains : comparée à elle", two and one and bare and (withTwo or 0) < bare / 2)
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
local baron, gone = nil, true
for _, h in ipairs(heads()) do if h.npc == 10440 then baron = h end end
for _, b in ipairs(WFODungeonFrame.lines) do if b._shown and b.npc == 10440 then gone = false end end
check("vaincu : portrait coché, compte à jour, son butin retiré", baron and baron.check._shown and clean(WFODungeonFrame.count._text):find("^Boss 1 / ") and gone)
-- Aile changée à la main
INAME = "Stratholme"
st.wing = 1; ns:RefreshDungeonWindow()
check("aile vivante affichée", clean(WFODungeonFrame.title._text):find("Vivante") ~= nil)
-- Repli
ns.db.dungeonWin = { folded = true }; ns:RefreshDungeonWindow()
local shown = 0
for _, b in ipairs(WFODungeonFrame.lines) do if b._shown then shown = shown + 1 end end
check("repliée : ni liste ni portraits, les boss vaincus restent comptés", shown == 0 and #heads() == 0 and clean(WFODungeonFrame.count._text):find("^Boss %d") ~= nil)
ns.db.dungeonWin.folded = false
-- Spé du personnage : nommée à droite de « Pour toi », et suivie quand elle change (talents, double spé, choix)
local function spec() for _, b in ipairs(WFODungeonFrame.lines) do if b._shown and clean(b.text._text) == "Pour toi" then return clean(b.right._text) end end return "" end
local spec0 = ns.SpecOnly(ns:GetProfile().name)
ns:RefreshDungeonWindow()
check("la spé utilisée pour les gains", spec():find(spec0, 1, true) == 1)
ns:SetOverride("PALADIN_PROT")
RunTimers()
check("spé changée (Protection) : fenêtre recalculée pour la nouvelle spé", spec():find("^Protection") ~= nil)
ns:SetOverride(nil)
FireEvent("ACTIVE_TALENT_GROUP_CHANGED")
RunTimers()
check("changement de jeu de talents : fenêtre suivie", spec():find(spec0, 1, true) == 1)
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
local print0 = ns.Notice
ns.Notice = function(m) said[#said + 1] = m end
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
ns.Notice = print0
ns.opts.dungeonWindow = true
-- Noms des boss reçus après coup : jamais de réouverture forcée (Items.lua)
check("noms des boss reçus : pas de réouverture forcée", not ns.UpdateDungeonWindow or not io.open("FORGEVER/Items.lua"):read("*a"):find("UpdateDungeonWindow, ns, true", 1, true))

-- Sortie
INSIDE = false; ns:UpdateDungeonWindow()
check("en sortant : fenêtre fermée", not WFODungeonFrame._shown)
if fails > 0 then os.exit(1) end
