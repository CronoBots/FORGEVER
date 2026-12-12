-- Lot B2 : vendeurs de grimoires du démoniste (repère d'un clic, ce que chacun vend, qui vend chaque grimoire) et maître
-- d'une autre classe vu en entier (techniques de familier à part, sorts de quête de classe, maîtrises d'armes, grimoires).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARLOCK", level = 30, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
C_Spell = C_Spell or {}
C_Spell.GetSpellName = C_Spell.GetSpellName or function(id) return "Sort" .. id end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local pins = {}
ns.GoTo = function(map, x, y, name, open) pins[#pins + 1] = { map = map, x = x, y = y, name = name, open = open }; return true end
local function find(pred) for _, d in ipairs(WFOHubFrame.list) do if pred(d) then return d end end end
local function header(h) return find(function(d) return d.header and d.header:find(h, 1, true) == 1 end) end

-- Vendeurs de grimoires : ceux de ton camp seulement, Greshka compris, ce que vendent ceux hors des capitales
local vs = ns:DemonTomeVendors()
local names, side = {}, true
for _, v in ipairs(vs) do names[v.name] = v; side = side and v.side == "H" end
check("vendeurs de la Horde seulement", #vs == 7 and side, #vs)
check("Greshka (Marais des Chagrins) ajouté", names.Greshka and names.Greshka.map == 1435 and names.Greshka.all)
check("Kurgul (Orgrimmar) vend tout", names.Kurgul and names.Kurgul.all and not names.Kurgul.only)
check("Hraug : diablotin seulement", names.Hraug and names.Hraug.only and #names.Hraug.only == 1 and names.Hraug.only[1] == "diablotin", names.Hraug and table.concat(names.Hraug.only or {}, ","))
-- Qui vend chaque grimoire
local function who(item, fam) local t = {} for _, v in ipairs(ns:DemonTomeVendors(item, fam)) do t[#t + 1] = v.name end table.sort(t) return table.concat(t, ",") end
check("Dévorer la magie (rang 3) : Greshka seulement côté Horde", who(16382, "Felhunter") == "Greshka", who(16382, "Felhunter"))
check("Fouet de la douleur (rang 5) : les capitales et Greshka", who(16373, "Succubus") == "Greshka,Kurgul,Martha Strain", who(16373, "Succubus"))
check("grimoire du marcheur : Kitha et Gina Lang aussi", who(16351, "Voidwalker"):find("Kitha", 1, true) and who(16351, "Voidwalker"):find("Gina Lang", 1, true) and not who(16351, "Voidwalker"):find("Hraug", 1, true), who(16351, "Voidwalker"))
check("incube : mêmes vendeurs que la succube", who(16375, "Incubus") == who(16375, "Succubus"))
PLAYER.faction = "Alliance"
check("Alliance : Dévorer la magie chez Jubahl seulement", who(16382, "Felhunter") == "Jubahl Cherche-corps", who(16382, "Felhunter"))
PLAYER.faction = "Horde"
-- Carte : Greshka a son repère avec les autres vendeurs
ns:SetConfort("lmTrainers", true)
local onMap = false
for _, p in ipairs(ns._MapServices(1435)) do if p.name == "Greshka" then onMap = true end end
check("Greshka sur la carte du Marais des Chagrins", onMap)

-- Page « Sorts à apprendre » du démoniste : vendeurs, un clic pose un repère ; chaque grimoire dit qui le vend
ns:ShowHub("trainer")
check("page : section des vendeurs de grimoires", header("Vendeurs de grimoires") ~= nil)
local row = find(function(d) return d.key == "demon:Hraug" end)
check("vendeur hors capitale : ce qu'il vend", row and row.sub:find("seulement", 1, true) and row.sub:find("diablotin", 1, true), row and row.sub)
row.onClick()
check("clic sur un vendeur : repère et carte", #pins == 1 and pins[1].map == 1411 and pins[1].name == "Hraug" and pins[1].open == true)
local tome = find(function(d) return d.id == 16382 end)
local tip = tome and tome.tipLines and tome.tipLines()
check("infobulle d'un grimoire : vendu par Greshka", tip and tip[1] and tip[1]:find("Greshka", 1, true), tip and tip[1])

-- Autre classe : chasseur vu par un démoniste
local hub = WFOHubFrame
hub.trainerClass = "HUNTER"; ns:ShowHub("trainer")
check("chasseur : section des techniques de familier", header("Techniques de familier") ~= nil)
local petInLevels, sawPet = false, false
for _, d in ipairs(hub.list) do
  if d.header then sawPet = d.header:find("Techniques de familier", 1, true) == 1 or (sawPet and not d.header:find("Par une quête", 1, true) and not d.header:find("Maîtrises", 1, true)) end
  if not sawPet and d.spellID and ns.PET_ABILITY[d.spellID] then petInLevels = true end
end
check("chasseur : les techniques ne sont plus « chez le maître de classe »", not petInLevels)
local qh = header("Par une quête de classe")
check("chasseur : sorts appris par une quête de classe", qh ~= nil)
local qrow = find(function(d) return d.spellID == 1515 end) -- Apprivoiser une bête
check("Apprivoiser une bête : par quête, niveau 10", qrow and qrow.sub:find("Niveau 10", 1, true) and qrow.onClick, qrow and qrow.sub)
qrow.onClick()
check("clic : quêtes de classe du chasseur", hub.page == "cquests", hub.page)
hub.trainerClass = "HUNTER"; ns:ShowHub("trainer")
check("chasseur : maîtrises d'armes", header("Maîtrises d'armes") ~= nil)
local arm = find(function(d) return d.key and d.key:find("^arme:") end)
local n0 = #pins
if arm then arm.onClick() end
check("maîtrise : clic pour un repère chez le maître d'armes", arm and #pins == n0 + 1)
check("chasseur : pas de grimoires", header("Grimoires du démon") == nil)

-- Autre classe : démoniste vu par un guerrier
PLAYER = { class = "WARRIOR", level = 30, faction = "Horde", name = "Drakotan" }
hub.trainerClass = "WARLOCK"; ns:ShowHub("trainer")
check("démoniste vu d'ailleurs : grimoires et vendeurs", header("Grimoires du démon") and header("Vendeurs de grimoires"))
check("démoniste vu d'ailleurs : pas de techniques de familier", header("Techniques de familier") == nil)
hub.trainerClass = nil

print(fails == 0 and "MAÎTRE B2 OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
