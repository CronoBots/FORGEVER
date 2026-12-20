-- Quêtes des 9 donjons propres à Forever (InstQuestsForever.lua) : présentes, bien rangées par camp, préalables et suites
dofile("tools/test/wowmock.lua")
PLAYER = { class = "PALADIN", level = 50, faction = "Alliance", name = "Test" }
DONE = {}
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local ZONES = { 16919, 16611, 16732, 16544, 16550, 16842, 16620, 16554, 16667 }
for _, z in ipairs(ZONES) do
  local l = ns.INST_QUESTS[z]
  check("quêtes du donjon " .. z .. " (" .. tostring(ns.INSTANCE_INFO[z] and ns.INSTANCE_INFO[z][4]) .. ")", l and #l >= 2)
end
check("les anciens donjons gardent leurs quêtes", ns.INST_QUESTS[209] and #ns.INST_QUESTS[209] >= 3)

-- Chaque ligne : 15 champs (16 pour une quête de classe), nom français et anglais, niveau requis, aucune quête en double
local bad, seen, dup = {}, {}, {}
for _, z in ipairs(ZONES) do
  for _, raw in ipairs(ns.INST_QUESTS[z] or {}) do
    local f = {}
    for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
    local id = tonumber(f[1])
    -- (16e champ : classes d'une quête de classe)
    if not (#f == 15 or (#f == 16 and f[16]:match("^[A-Z,]+$"))) or not id or f[9] == "" or f[12] == "" or not tonumber(f[3]) then bad[#bad + 1] = raw:sub(1, 60) end
    if f[4] ~= "" and f[4] ~= "A" and f[4] ~= "H" then bad[#bad + 1] = raw:sub(1, 60) end
    if id and seen[id] then dup[#dup + 1] = id end
    if id then seen[id] = true end
  end
end
check("lignes complètes (15 champs, noms, niveau requis)", #bad == 0)
if #bad > 0 then print("  ", table.concat(bad, " / ")) end
check("aucune quête rangée deux fois", #dup == 0)

local function byId(z)
  local t = {}
  for _, q in ipairs(ns:InstanceQuests(z)) do t[q.qid] = q end
  return t
end

-- Prison d'Alcaz, côté Alliance : la prison secrète après « Le retour du roi ? », pas les quêtes de la Horde
local a = byId(16620)
check("Alcaz (Alliance) : La prison secrète", a[95262] ~= nil)
check("Alcaz (Alliance) : pas les quêtes du sergent Ulka", a[96332] == nil and a[95309] == nil)
check("Alcaz : préalable pas fait → « préalable »", a[95262] and a[95262].state == "pre")
check("Alcaz : suite de quêtes du début à la fin", a[95262] and a[95262].chain and a[95262].chain[1].qid == 95194
  and a[95262].chain[#a[95262].chain].qid == 95263)
check("Alcaz : nom du préalable connu", a[95262] and a[95262].preNames[1] and a[95262].preNames[1].name ~= ""
  and not a[95262].preNames[1].name:find("^Quête n°"))
check("Alcaz : la quête des deux camps (Mason Connery)", a[96335] ~= nil)
DONE[95198] = true
a = byId(16620)
check("Alcaz : préalable rendu → à prendre", a[95262] and a[95262].state == "ok")
local pq = a[95262]
check("Alcaz : donneur et sa zone connus", pq and pq.npcName and pq.npcName ~= "" and pq.npcZone == 15)
check("Alcaz : objectif en français", pq and pq.obj and pq.obj ~= "" and pq.obj ~= "Enter Alcaz Prison and learn what became of the King of Stormwind.")

-- Niveau trop bas : la Prison d'Alcaz demande le niveau 48
PLAYER.level = 30
a = byId(16620)
check("niveau trop bas → « niveau »", a[96335] and a[96335].state == "low")
PLAYER.level = 50

-- Côté Horde : les quêtes du sergent Ulka, plus celles de l'Alliance
PLAYER.faction = "Horde"
local h = byId(16620)
check("Alcaz (Horde) : quêtes du sergent Ulka", h[96332] ~= nil and h[95309] ~= nil)
check("Alcaz (Horde) : pas la prison secrète", h[95262] == nil)
local d = byId(16544)
check("Dalaran (Horde) : Cœur de perturbation après Du sang dans les rues", d[96984] and d[96984].pre[1] == 92434)
check("Dalaran (Horde) : la suite part de l'introduction", d[96984] and d[96984].chain and d[96984].chain[1].qid == 544)
local k = byId(16842)
check("Krol'dok (Horde) : quête de Da'grosh", k[94975] ~= nil)
PLAYER.faction = "Alliance"

-- Interface en anglais : nom et objectif officiels
ns.LANG = "en"
a = byId(16620)
check("anglais : objectif anglais", a[95262] and a[95262].obj == "Enter Alcaz Prison and learn what became of the King of Stormwind.")
ns.LANG = "fr"

-- Fenêtre « quêtes de la région » : le donjon d'une quête est trouvé
check("le donjon d'une quête est connu", ns._InstQuestRows and #ns._InstQuestRows(16620) > 0)

print(fails == 0 and "Tout est bon." or (fails .. " échec(s)"))
