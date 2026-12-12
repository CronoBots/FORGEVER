-- Fenêtre de jet du jeu (Besoin / Cupidité) : étoile sur un objet de la liste de souhaits, flèche sur une amélioration,
-- rien d'écrit sur les cadres du jeu, rien quand l'option est coupée (coupée au départ, comme toute nouveauté).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Deux fenêtres de jet du jeu, chacune avec son icône
local frames = {}
for i = 1, 2 do
  local f = MockFrame.new("GroupLootFrame" .. i)
  rawset(f, "IconFrame", MockFrame.new())
  frames[i] = f
end
local LINKS = { [11] = LINK(19019), [12] = LINK(18832), [13] = LINK(2589) }
GetLootRollItemLink = function(id) return LINKS[id] end
INSTANT[19019], INSTANT[18832], INSTANT[2589] = "INVTYPE_WEAPON", "INVTYPE_WEAPON", "INVTYPE_NON_EQUIP_IGNORE"
local UP = { [18832] = true }
ns.IsUpgrade = function(_, link) return UP[tonumber(link:match("item:(%d+)"))] or false end
ns.CanUseRollItem = function() return true end
ns.GetItemStatTable = function() return {} end
ns:Wishlist()[19019] = true
local marks = ns._RollMarks
local function shown(f) local m = marks[f]; return (m and m.star._shown and "étoile" or "") .. (m and m.arrow._shown and "flèche" or "") end

check("coupée au départ", not ns:ConfortOn("rollMarks"))
rawset(frames[1], "rollID", 11); frames[1]:Show()
check("coupée : rien sur la fenêtre", shown(frames[1]) == "")
ns:SetConfort("rollMarks", true); RunTimers()
check("allumée : étoile sur l'objet de la liste de souhaits", shown(frames[1]) == "étoile", shown(frames[1]))
frames[1]:Hide(); rawset(frames[1], "rollID", 12); frames[1]:Show()
check("même fenêtre, autre jet : flèche d'amélioration, plus d'étoile", shown(frames[1]) == "flèche", shown(frames[1]))
ns:Wishlist()[18832] = true; frames[1]:Hide(); frames[1]:Show()
check("souhait et amélioration : les deux", shown(frames[1]) == "étoileflèche", shown(frames[1]))
rawset(frames[2], "rollID", 13); frames[2]:Show()
check("objet qui ne se porte pas : rien", shown(frames[2]) == "")
check("rien d'écrit sur les cadres du jeu", rawget(frames[1], "WFOArrow") == nil and rawget(frames[1].IconFrame, "WFOArrow") == nil)
ns:SetConfort("rollMarks", false); RunTimers()
check("recoupée : marques effacées", shown(frames[1]) == "")
print(fails == 0 and "MARQUES DES JETS OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
