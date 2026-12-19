-- Jeux de la guilde retirés (demandé le 13/12/2026 : « Supprime complètement le module de jeux, ça surcharge pour
-- rien ») : plus de fichier, de bouton, d'option, de commande, de touche ni d'info sur la barre ; ce que la sauvegarde
-- gardait d'eux est effacé une fois, profils de réglages compris, et le reste ne bouge pas.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Dubois" }
IsInGuild = function() return true end
local function layout()
  return { hiddenPages = { ["g:games"] = true, ["g:map"] = true }, navOrder = { guild = { "g:games", "g:bank", "g:games" } },
    toolBar = { items = { games = true, gold = true }, order = { "gold", "games", "time" } } }
end
local L = layout()
WFO_DB = { optsV = 10, gameStats = { ["Drakotan Dubois-"] = { by = { D = { w = 1, l = 0, d = 0, n = 1 } }, log = {} } },
  jeuxPos = { l = 10, t = 20 }, jeu = "M", confort = { guildGames = true, bagFade = true, bagSort = true }, frozen310 = { guildGames = true, bagFade = true },
  profiles = { Raid = { c = { guildGames = true, bagFade = false }, o = {}, l = layout() } },
  hiddenPages = L.hiddenPages, navOrder = L.navOrder, toolBar = L.toolBar }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function same(a, b) return table.concat(a or {}, " ") == table.concat(b, " ") end

-- 1) La sauvegarde : ce qui venait des jeux est effacé, le reste gardé
local db = WFO_DB
check("parties, place de la fenêtre et dernier jeu effacés", db.gameStats == nil and db.jeuxPos == nil and db.jeu == nil)
check("option effacée, les autres gardées", db.confort.guildGames == nil and db.confort.bagFade == true)
check("tri des sacs à l'ouverture retiré : oublié aussi", db.confort.bagSort == nil)
check("réglages de départ : seulement l'option des jeux oubliée", db.frozen310.guildGames == nil and db.frozen310.bagFade == true)
check("bouton masqué « Jeux » oublié, « Carte » reste masquée", db.hiddenPages["g:games"] == nil and db.hiddenPages["g:map"] == true)
check("ordre du menu de la guilde sans « Jeux »", same(db.navOrder.guild, { "g:bank" }), table.concat(db.navOrder.guild, " "))
check("barre d'infos : plus d'info des jeux, le reste dans l'ordre", db.toolBar.items.games == nil and db.toolBar.items.gold == true and same(db.toolBar.order, { "gold", "time" }))
local p = db.profiles.Raid
check("profil « Raid » : option des jeux oubliée, ses autres choix gardés", p.c.guildGames == nil and p.c.bagFade == false)
check("profil « Raid » : menu et barre nettoyés", p.l.hiddenPages["g:games"] == nil and p.l.hiddenPages["g:map"] == true
  and same(p.l.navOrder.guild, { "g:bank" }) and p.l.toolBar.items.games == nil and same(p.l.toolBar.order, { "gold", "time" }))

-- 2) Plus aucune trace dans l'addon
check("plus d'option « Jeux entre membres de la guilde »", ns.ConfortRow("guildGames") == nil and ns.ConfortRow("guildGamesOpen") == nil)
check("plus de fenêtre des jeux", ns.ShowGuildGames == nil and ns.GuildGamesOn == nil and ns.GuildGamesOpenTables == nil and FORGEVERJeux == nil)
ns:ShowHub("g:overview")
check("menu de la guilde sans « Jeux »", WFOHubFrame.navGuild and WFOHubFrame.navButtons["g:games"] == nil and WFOHubFrame.navButtons["g:map"] == nil)
check("plus de touche « Jeux de la guilde »", BINDING_NAME_FORGEVER_GAMES == nil)
local items = {}
for _, d in ipairs(ns._InfoBarItems) do items[d.key] = d end
check("plus d'info des jeux sur la barre", items.games == nil and items.gold ~= nil)
local ok, err = pcall(SlashCmdList.WFOPTIMIZER, "jeux")
check("/wfo jeux : plus rien, sans erreur", ok and FORGEVERJeux == nil, err)
local found = false
for _, x in ipairs((ns:FindAnything("morpion", nil, 30))) do if tostring(x.name):find("Jeux", 1, true) then found = true end end
check("la recherche ne propose plus les jeux", not found)
local function read(f) local h = io.open(f, "rb"); if not h then return nil end local s = h:read("a"); h:close(); return s end
check("fichier des jeux supprimé, plus chargé", read("FORGEVER/JeuxGuilde.lua") == nil and not read("FORGEVER/FORGEVER.toc"):find("JeuxGuilde", 1, true))
check("touche retirée des raccourcis du jeu", not read("FORGEVER/Bindings.xml"):find("FORGEVER_GAMES", 1, true))
local help = read("FORGEVER/Main.lua")
check("aide des commandes sans les jeux", not help:find("/wfo jeux", 1, true) and not help:find("/wfo games", 1, true))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("JEUX RETIRÉS OK") end
