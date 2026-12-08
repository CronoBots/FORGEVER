-- Page Équipement : noms d'objets reçus du serveur après coup (composants, améliorations) : le panneau de droite
-- se remplit de nouveau tout seul, au lieu de garder « Objet en chargement… »
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns:ShowHub("home")
local hub = WFOHubFrame

-- Amélioration de la tête : un objet dont le nom n'est pas encore connu du jeu
local realBest, realInfo, realCInfo = ns.BestInGame, GetItemInfo, C_Item.GetItemInfo
local NEW = 249999
ns.ITEMS_NAME = ns.ITEMS_NAME or {}
ns.ITEMS_NAME[NEW] = nil
ns.BestInGame = function() return {
  { group = { key = "head", slots = { 1 } }, list = { { d = { id = NEW, loc = "INVTYPE_HEAD", q = 4 }, pct = 12, gain = 12 } } },
} end
local function detailText()
  local t = {}
  for _, l in ipairs(hub.detail.lines) do if l.v:IsShown() then t[#t + 1] = l.v:GetText() or "" end end
  return table.concat(t, " | ")
end

hub.selKey = "content"
ns:ShowHub("gear")
check("résumé : nom pas encore reçu, « Objet en chargement… »", detailText():find("Objet en chargement", 1, true) ~= nil)

-- Le serveur répond : nom connu, événement du jeu
local function known(id) if id == NEW then return "Heaume de l'essai", nil, 4 end return realInfo(id) end
GetItemInfo = known; C_Item.GetItemInfo = known
FireEvent("GET_ITEM_INFO_RECEIVED", NEW, true); RunTimers()
print("  résumé :", detailText())
check("résumé rempli de nouveau tout seul : vrai nom", detailText():find("Heaume de l'essai", 1, true) ~= nil
  and not detailText():find("Objet en chargement", 1, true))

-- Pièce choisie : son détail se remplit aussi
GetItemInfo = realInfo; C_Item.GetItemInfo = realCInfo
hub.selKey = "slot:1"
ns:ShowHub("gear")
check("détail de la pièce : nom pas encore reçu", detailText():find("Objet en chargement", 1, true) ~= nil)
GetItemInfo = known; C_Item.GetItemInfo = known
FireEvent("GET_ITEM_INFO_RECEIVED", NEW, true); RunTimers()
print("  détail :", detailText())
check("détail de la pièce rempli de nouveau tout seul", hub.selKey == "slot:1" and detailText():find("Heaume de l'essai", 1, true) ~= nil)

GetItemInfo = realInfo; C_Item.GetItemInfo = realCInfo
ns.BestInGame = realBest

-- Objet inconnu du jeu (réponse « échec ») : pas de nouveau remplissage, donc pas de demandes en boucle
local calls, realRefresh = 0, ns.RefreshHubItems
ns.RefreshHubItems = function(...) calls = calls + 1; return realRefresh(...) end
FireEvent("GET_ITEM_INFO_RECEIVED", 1, false); RunTimers()
check("objet inconnu du jeu : pas de nouveau remplissage", calls == 0)
FireEvent("GET_ITEM_INFO_RECEIVED", 2, true); RunTimers()
check("objet reçu : remplissage", calls == 1)
ns.RefreshHubItems = realRefresh

-- Textes de la page qui tiennent sur une ligne, menu sans nom coupé
check("sous-titre de la page Équipement court (une ligne)", #hub.pageSub:GetText() <= 110)
local navOk = false
for _, b in ipairs(hub.navButtons or {}) do if b.text and b.text:GetText() == "Objets à venir" then navOk = true end end
local src = io.open("WowForeverOptimizer/Hub.lua"):read("a")
check("menu : « Objets à venir » (plus « Prochaines mises à… » coupé)", navOk or src:find('{ "upcoming", "Objets à venir"', 1, true) ~= nil)
-- Colonnes de pièces sur toute la hauteur : la dernière sur la même ligne que les armes
local a = hub.armory
check("colonnes sur toute la hauteur du cadre (dernière pièce à la ligne des armes)",
  src:find("(H - 40 - 38 - 14) / 7", 1, true) ~= nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("NOMS OK") end
