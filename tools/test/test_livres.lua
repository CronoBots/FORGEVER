-- Livres de bibliothèque : les 38 livres de Forever, ceux rapportés, à rapporter, à trouver, et les trois récompenses
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local B = ns.LIEUX.livres
check("38 livres connus", #B == 38, #B)
-- 12 rapportés, la première récompense prise ; le 13e dans les sacs, le 14e à la banque
local DONE = { [78150] = true }
for i = 1, 12 do DONE[B[i][1]] = true end
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
local oldCount = C_Item.GetItemCount
C_Item.GetItemCount = function(id, bank)
  if id == B[13][2] then return 1 end
  if id == B[14][2] then return bank and 1 or 0 end
  return 0
end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local books, n = ns.LibraryBooks()
check("états : 12 rapportés, 1 dans les sacs, 1 à la banque, 24 à trouver", n.done == 12 and n.bag == 1 and n.bank == 1 and n.todo == 24, n.done .. "/" .. n.bag .. "/" .. n.bank .. "/" .. n.todo)
check("paliers vérifiés : 78150, 79536, 82208", ns.BOOK_TIERS[1].q == 78150 and ns.BOOK_TIERS[2].q == 79536 and ns.BOOK_TIERS[3].q == 82208 and #ns.BOOK_TIERS[3].items == 3)

local GO
local oldGo = ns.GoTo
ns.GoTo = function(map, x, y, label) GO = { map, x, y, label }; return true end
ns:ShowHub("books"); local hub = WFOHubFrame
check("page ouverte", hub.page == "books" and hub.pageTitle._text == "Livres de bibliothèque", hub.pageTitle._text)
check("bibliothécaire de la Horde", tostring(hub.pageSub._text):find("Owen Thadd", 1, true) ~= nil, hub.pageSub._text)
check("tuile : 12 / 38", FORGEVER_NS._HeroFrame:IsShown() and FORGEVER_NS._HeroFrame.stats[1].value._text == "12 / 38", FORGEVER_NS._HeroFrame.stats[1].value._text)
check("tuile : 8 livres avant la prochaine récompense", FORGEVER_NS._HeroFrame.todo._text:find("encore 8 ", 1, true) ~= nil, FORGEVER_NS._HeroFrame.todo._text)
local L = hub.list
local heads, keys, items = {}, {}, 0
for i = 1, #L do
  local d = L[i]
  if d.header then heads[d.header] = d.count end
  if d.key then keys[d.key] = d end
  if tostring(d.key):find("^livreo:") then items = items + 1 end
end
check("à rapporter : 2", heads["À rapporter"] == 2, heads["À rapporter"])
check("à trouver : 24", heads["À trouver"] == 24, heads["À trouver"])
check("rapportés : 12", heads["Rapportés"] == 12, heads["Rapportés"])
check("première récompense reçue", keys["livret:78150"] and keys["livret:78150"].right == "Reçue")
check("deuxième : encore 8", keys["livret:79536"] and tostring(keys["livret:79536"].right):find("8") ~= nil, keys["livret:79536"] and keys["livret:79536"].right)
check("objets au choix des paliers pas encore reçus (2 + 3)", items == 5, items)
local todo = keys["livre:" .. B[20][1]]
check("livre à trouver : clic, repère sur la carte", todo and todo.onClick and (todo.onClick() or true) and GO and GO[1] == B[20][3] and GO[2] == B[20][4])
-- Le sujet Donjons a la vue « Livres de bibliothèque »
SlashCmdList.WFOPTIMIZER("livres")
check("/wfo livres", hub.page == "books")
ns.GoTo, C_Item.GetItemCount = oldGo, oldCount
print(fails == 0 and "OK     livres de bibliothèque" or ("ÉCHEC  " .. fails))
