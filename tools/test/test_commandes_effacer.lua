-- Commandes /wfo du lot D2 (comme OneForAll : /ofa errors clear, /ofa reset) : effacer les erreurs notées de l'addon,
-- retirer les marques de livres posées à la main. Réponse seulement à la commande (ns.Print), en français et en anglais.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local function last() return CHAT[#CHAT] or "" end
local wfo = SlashCmdList.WFOPTIMIZER
SCREEN = {} -- (mots de la connexion oubliés)

-- Erreurs
ns.db.errLog = { ["Guide.lua:12: oups"] = { n = 3, t = time() }, ["Hub.lua:40: aïe"] = { n = 1, t = time() } }
local same = ns.db.errLog
wfo("erreurs")
check("/wfo erreurs : la liste", last():find("2 erreurs notées", 1, true) ~= nil, last())
wfo("erreurs effacer")
check("/wfo erreurs effacer : vidée", next(ns.db.errLog) == nil and ns.db.errLog == same and last():find("2 erreur(s) effacée(s)", 1, true) ~= nil, last())
wfo("erreurs")
check("plus rien de noté", last():find("Aucune erreur", 1, true) ~= nil, last())
ns:LogError("Test.lua:1: encore")
check("l'addon note de nouveau ses erreurs", ns.db.errLog["Test.lua:1: encore"] ~= nil)
ns.LANG = "en"; wfo("errors clear"); ns.LANG = "fr"
check("/wfo errors clear : en anglais aussi", next(ns.db.errLog) == nil and last():find("1 error(s) cleared", 1, true) ~= nil, last())
wfo("erreurs guilde")
check("/wfo erreurs guilde : toujours les rapports de la guilde", last():find("rapport", 1, true) ~= nil, last())

-- Marques des livres
local c = ns.ConfortChar()
c.booksMarked = { [78100] = true, [78101] = true, [78102] = true }
wfo("livres effacer")
check("/wfo livres effacer : marques retirées", c.booksMarked == nil and last():find("3 marque(s) de livre retirée(s)", 1, true) ~= nil, last())
wfo("books clear")
check("rien à retirer : dit", last():find("Aucun livre marqué", 1, true) ~= nil, last())
local opened
local oldShow = ns.ShowHub
ns.ShowHub = function(_, p) opened = p end
wfo("livres")
check("/wfo livres : toujours la page des livres", opened == "books")
ns.ShowHub = oldShow

-- Aide
CHAT = {}
wfo("aide")
local all = table.concat(CHAT, "\n")
check("aide : les nouvelles commandes", all:find("/wfo partage", 1, true) and all:find("/wfo livres effacer", 1, true) and all:find("/wfo erreurs effacer", 1, true))
check("rien à l'écran pour ces réponses", #SCREEN == 0, SCREEN[1])

print(fails == 0 and "TOUT VA BIEN" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
