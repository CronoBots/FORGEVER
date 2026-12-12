-- Crochetage des voleurs : une entrée dans « Monter son métier » (sa compétence), et où monter, étape par étape
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
ns.MyProfessions = function() return { { name = "Couture", rank = 60, max = 75, skillLine = 197, icon = 1 } } end
local class, level = "HUNTER", 30
UnitClass = function() return "Voleur", class end
UnitLevel = function() return level end
local SK = 110
ns.SkillLines = function() return { { name = "Armes", header = true }, { name = "Crochetage", rank = SK, max = 150 } } end
local MAPS = {}
C_Map.GetMapInfo = function(m) MAPS[m] = true; return { mapID = m, name = "Carte" .. m } end
local opened; ns.OpenMapOn = function(m) opened = m end

check("pas voleur : pas de crochetage", ns.LockpickSkill() == nil)
class = "ROGUE"
local r, m = ns.LockpickSkill()
check("voleur : sa compétence lue dans la fenêtre Compétences", r == 110 and m == 150, r)
check("plafond : 5 fois ton niveau", ns.LockpickCap() == 150)
level = 70; check("jamais plus de 300", ns.LockpickCap() == 300); level = 30

-- Entrée dans la colonne des métiers
ns:ShowHub("plan"); local hub = WFOHubFrame
hub.profTab, hub.planLine = "plan", nil
ns:ShowHub("profs")
local v = hub.craftView
local entry
for _, b in ipairs(v.nav) do if b._shown and b.name._text == "Crochetage" then entry = b end end
check("une entrée « Crochetage », avec ta compétence", entry and entry.sub._text == "110 / 150", entry and entry.sub._text)
entry._scripts.OnClick(entry)
check("clic : sa page", hub.planLine == ns.LOCKPICK and hub.pageSub._text:find("5 fois ton niveau", 1, true), hub.pageSub._text)
local rows = {}
for _, x in ipairs(hub.rows) do if x:IsShown() and x.data and tostring(x.data.key):find("^lock:") then rows[#rows + 1] = x.data end end
check("quatre étapes de 1 à 300", #rows == 4, #rows)
check("étape en cours : 100 à 150, au rivage de Zoram", rows[2] and rows[2].right == "en cours" and rows[2].sub:find("Zoram", 1, true), rows[2] and rows[2].right)
check("étape passée : faite", rows[1] and rows[1].right == "fait")
rows[3].onClick()
check("clic : la carte de la zone", opened == 1418, opened)
-- Au plafond de ton niveau : il faut prendre un niveau
SK = 150; ns:ShowHub("profs")
local capRow
for _, x in ipairs(hub.rows) do if x:IsShown() and x.data and x.data.key == "lockcap" then capRow = x.data end end
check("au plafond : prendre un niveau", capRow ~= nil)
print(fails == 0 and "OK     crochetage" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
