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

-- Au-dessus de la fenêtre du jet : le gain pour toi et pour les membres du groupe qui ont l'addon, le plus gros d'abord, dans le
-- cadre des infobulles du jeu (comme les autres petites fenêtres posées sur le jeu)
local templates = {}
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tpl, ...) local f = oCF(kind, name, parent, tpl, ...); templates[f] = tpl; return f end
ns.UpgradeGain = function() return 8.4, 6 end
local GAIN = { Kern = { [18832] = 21.5, [2589] = 3 }, Lia = { [18832] = 2.3 } }
ns.GroupMembersWithAddon = function()
  return { { name = "Kern Dubois-", rec = { class = "MAGE", n = "Kern" } }, { name = "Lia Roc-", rec = { class = "PRIEST", n = "Lia" } } }
end
ns.MemberUpgrade = function(_, rec, id) return GAIN[rec.n][id] end
local function who(f) local m = marks[f]; return m and m.who and m.who._shown and m.who.text._text or "" end
frames[1]:Hide(); rawset(frames[1], "rollID", 12); frames[1]:Show()
local t = who(frames[1])
check("le gain, et à qui d'autre il sert : montré au départ", ns:ConfortOn("rollWho") and t ~= "", t)
local k, me, l = t:find("Kern", 1, true), t:find("Toi", 1, true), t:find("Lia", 1, true)
check("le plus gros gain d'abord : Kern, toi, puis Lia", k and me and l and k < me and me < l, t)
check("gains écrits", t:find("+21.5", 1, true) and t:find("+8.4", 1, true) and t:find("+2.3", 1, true), t)
check("dans le cadre des infobulles du jeu", templates[marks[frames[1]].who] == "TooltipBackdropTemplate")
rawset(frames[2], "rollID", 13); frames[2]:Hide(); frames[2]:Show()
t = who(frames[2])
check("objet qui ne t'améliore pas mais sert à Kern : sa ligne seule, sans étoile ni flèche", t:find("Kern", 1, true) and not t:find("Toi", 1, true) and shown(frames[2]) == "", t)
ns.GroupMembersWithAddon = function() return {} end
frames[2]:Hide(); frames[2]:Show()
check("personne à qui il sert : rien au-dessus de la fenêtre", who(frames[2]) == "")
ns:SetConfort("rollWho", false); RunTimers()
check("« le gain » coupé : plus rien au-dessus, la flèche reste", who(frames[1]) == "" and shown(frames[1]) == "étoileflèche", who(frames[1]))
ns:SetConfort("rollWho", true); RunTimers()
check("remis : revient", who(frames[1]) ~= "")
CreateFrame = oCF

ns:SetConfort("rollMarks", false); RunTimers()
check("recoupée : marques effacées", shown(frames[1]) == "" and who(frames[1]) == "")
print(fails == 0 and "MARQUES DES JETS OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
