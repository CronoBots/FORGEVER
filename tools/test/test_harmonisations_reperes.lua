-- Harmonisations : pour chaque étape, un repère au départ (clic) et un autre où la rendre (clic droit), son niveau et
-- son objectif ; une étape dans un donjon pose son repère à l'entrée ; toutes les quêtes des chaînes ont leurs données.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Alliance", name = "Drakotan" }
local DONE, INLOG = { [4182] = true }, {}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
C_QuestLog.IsOnQuest = function(id) return INLOG[id] or false end
function GetItemCount() return 0 end
C_Map.GetMapInfo = function(m) return { name = "Carte" .. m } end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Toutes les quêtes des chaînes (deux camps, set de donjon de chaque classe) ont leurs données
local missing = {}
local function each(steps) for _, st in ipairs(steps or {}) do for _, q in ipairs(st.q or {}) do if not ns.ATTUNE_QUESTS[q] then missing[#missing + 1] = q end end end end
for _, a in ipairs(ns.ATTUNEMENTS) do
  if a.steps and a.steps.Alliance then each(a.steps.Alliance); each(a.steps.Horde) else each(a.steps) end
end
for _, fac in ipairs({ "Alliance", "Horde" }) do
  for _, c in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
    PLAYER.faction, PLAYER.class = fac, c
    each(ns.DungeonSet().steps)
  end
end
PLAYER.faction, PLAYER.class = "Alliance", "WARRIOR"
check("chaque quête des chaînes a niveau, départ et rendu", #missing == 0, table.concat(missing, " "))

-- La quête 4183 : prise chez Helendis Riverhorn (Steppes ardentes), rendue au magistrat Solomon (Comté-du-Lac)
local aq = ns.AttuneQuest({ q = { 4183 } })
check("niveau et niveau requis", aq.lvl == 54 and aq.req == 48, tostring(aq.lvl) .. " " .. tostring(aq.req))
check("départ : Helendis, carte des Steppes ardentes", aq.s and aq.s.map == 1428 and aq.s.who == "Helendis Riverhorn", aq.s and aq.s.map)
check("rendu : le magistrat, carte de Comté-du-Lac", aq.e and aq.e.map == 1433 and aq.e.who == "Magistrat Solomon", aq.e and aq.e.who)
check("objectif en français", aq.obj and aq.obj:find("Comté-du-Lac", 1, true) ~= nil, aq.obj)
-- Étape dans un donjon : le repère va à son entrée
local w = ns.AttuneQuest({ q = { 4242 } })
local em, ex, ey = ns.InstanceEntrance(1584)
check("dans un donjon : repère à l'entrée des Profondeurs", w.s and w.s.map == em and w.s.x == ex and w.s.inst ~= nil, w.s and w.s.map)

-- Page : l'étape 2 d'Onyxia, dépliée (chaîne commencée)
ns:ShowHub("attune")
local row
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.data and r.data.key == "att:ony:2" then row = r end end
check("étape affichée", row ~= nil)
check("son niveau sous le titre", row and row.data.sub:find("niv. 54", 1, true) ~= nil, row and row.data.sub)
local went = {}
local GO = ns.GoTo
ns.GoTo = function(m, x, y, label) went = { m, x, y, label }; return true end
row._scripts.OnClick(row, "LeftButton")
check("clic : repère au départ", went[1] == 1428 and math.abs(went[2] - 85.8) < 0.01, went[1])
row._scripts.OnClick(row, "RightButton")
check("clic droit : repère où la rendre", went[1] == 1433, went[1])
ns.GoTo = GO
local tip = table.concat(row.data.tipLines(), "\n")
check("infobulle : niveau, objectif, départ et rendu", tip:find("Niveau 54 · dès le niveau 48", 1, true) and tip:find("Objectif :", 1, true)
  and tip:find("Départ :|r Helendis Riverhorn (Carte1428)", 1, true) and tip:find("À rendre :|r Magistrat Solomon (Carte1433)", 1, true) and true, tip)
-- Interface en anglais : noms anglais
ns.LANG = "en"
local en = ns.AttuneQuest({ q = { 4183 } })
check("en anglais : nom anglais du PNJ et objectif anglais", en.e.who == "Magistrate Solomon" and en.obj:find("Lakeshire", 1, true) ~= nil, en.e.who)
ns.LANG = "fr"
print(fails == 0 and "REPÈRES DES HARMONISATIONS OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
