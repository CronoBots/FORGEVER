-- Partager un objet dans la discussion (Maj + clic) : vrai lien si le jeu le connaît, sinon demandé puis son nom en clair ;
-- jamais un faux lien coloré, que le jeu refuse d'envoyer (objets à venir, nouveau raid : signalé le 19/12/2026).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 70, faction = "Horde", name = "Drakotan" }
local SENT = {}
ChatFrameUtil = { InsertLink = function(t) SENT[#SENT + 1] = t; return true end, OpenChat = function(t) SENT[#SENT + 1] = "open:" .. t end }
local KNOWN = { [100] = "|cffa335ee|Hitem:100::::::::70:::::|h[Lame connue]|h|r" }
C_Item = C_Item or {}
C_Item.GetItemInfo = function(id) if KNOWN[id] then return "Lame connue", KNOWN[id] end end
local asked = {}
C_Item.RequestLoadItemDataByID = function(id) asked[id] = true end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function last() return SENT[#SENT] end

ns.ShareItem(100); check("objet connu : son vrai lien", last() == KNOWN[100])
SENT = {}; ns.ShareItem(nil, KNOWN[100]); check("lien donné : envoyé tel quel", last() == KNOWN[100])
-- Pas encore chargé : demandé au jeu, puis son lien quand il arrive
SENT = {}; ns.ShareItem(200); check("pas chargé : demandé au jeu, rien d'envoyé tout de suite", asked[200] and #SENT == 0)
KNOWN[200] = "|cffa335ee|Hitem:200::::::::70:::::|h[Arrivé]|h|r"; RunTimers()
check("arrivé dans la seconde : son vrai lien", last() == KNOWN[200], last())
-- Jamais chargé (objet à venir) : son nom en clair, jamais un faux lien coloré
SENT = {}; ns.ITEMS_NAME = ns.ITEMS_NAME or {}; ns.ITEMS_NAME[300] = "Heaume du raid à venir"
ns.ShareItem(300, ns:ItemLinkOrName(300)); RunTimers()
check("objet à venir : nom en clair « [Nom] »", last() == "[Heaume du raid à venir]", last())
local fake = false
for _, s in ipairs(SENT) do if s:find("|c", 1, true) and not s:find("|H", 1, true) then fake = true end end
check("aucun faux lien coloré envoyé", not fake)
SENT = {}; ns.ShareItem(400); RunTimers(); check("objet sans nom connu : rien d'envoyé", #SENT == 0)
print(fails == 0 and "OK partage de lien" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
